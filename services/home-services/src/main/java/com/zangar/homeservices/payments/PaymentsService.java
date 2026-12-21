package com.zangar.homeservices.payments;

import static com.zangar.homeservices.payments.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.PaymentErrors.notFound;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Payment lifecycle over the provider seam: intents are created only for the owner's completed,
 * completion-confirmed order, for the server-computed amount (approved estimate total, else the fixed
 * price snapshot). Money movement itself is the provider's job; every transition appends an event.
 */
@Service
public class PaymentsService {

    public record MethodView(UUID id, String provider, String brand, String last4, boolean isDefault) {}

    public record Created(IntentView view, boolean created) {}

    private record MethodRow(UUID id, String brand, String last4) {}

    private record OrderAmount(String status, String priceType, Integer priceFrom, int approvedTotal, int approvedCount, boolean confirmed) {}

    private static final Set<String> SCENARIOS = Set.of("declined", "pending", "timeout");

    private final JdbcClient jdbc;
    private final PaymentProvider provider;
    private final int commissionBps;
    private final SettlementLedger ledger;
    private final PaymentIntentRepository intents;

    PaymentsService(JdbcClient jdbc, PaymentProvider provider,
                    @Value("${zangar.payments.commission-bps:0}") int commissionBps,
                    SettlementLedger ledger, PaymentIntentRepository intents) {
        if (commissionBps < 0 || commissionBps > 10_000) {
            throw new IllegalStateException("zangar.payments.commission-bps must be between 0 and 10000");
        }
        this.jdbc = jdbc;
        this.provider = provider;
        this.commissionBps = commissionBps;
        this.intents = intents;
        this.ledger = ledger;
    }

    private static String jsonValue(String v) {
        return v == null ? "null" : "\"" + v.replace("\\", "\\\\").replace("\"", "\\\"") + "\"";
    }

    private void requireProvider() {
        if ("none".equals(provider.id())) throw NonePaymentProvider.unavailable();
    }

    // ---- intents ---------------------------------------------------------------------------------------------------

    @Transactional
    public Created createIntent(String consumer, UUID orderId, String idempotencyKey) {
        requireProvider();
        String key = idempotencyKey == null || idempotencyKey.isBlank() ? null : idempotencyKey.strip();
        jdbc.sql("SELECT id FROM booking_request WHERE id = :id AND consumer_subject = :c FOR UPDATE")
                .param("id", orderId).param("c", consumer).query(UUID.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
        if (key != null) {
            jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:lockKey, 43))")
                    .param("lockKey",consumer + "/" + key).query((rs,n) -> true).single();
            Optional<IntentView> replay = intents.replay(consumer, key);
            if (replay.isPresent()) {
                if (!orderId.equals(replay.get().orderId())) throw invalidState("Payment key belongs to another order");
                return new Created(replay.get(), false);
            }
        }
        OrderAmount order = jdbc.sql("""
                        SELECT b.status, b.price_type, b.price_from,
                               (SELECT coalesce(sum(e.amount_tenge), 0) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved') AS approved_total,
                               (SELECT count(*) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved') AS approved_count,
                               EXISTS (SELECT 1 FROM completion_confirmation cc WHERE cc.booking_id = b.id) AS confirmed
                        FROM booking_request b WHERE b.id = :id AND b.consumer_subject = :c
                        """)
                .param("id", orderId).param("c", consumer)
                .query((rs, n) -> new OrderAmount(rs.getString("status"), rs.getString("price_type"),
                        (Integer) rs.getObject("price_from"), rs.getInt("approved_total"), rs.getInt("approved_count"), rs.getBoolean("confirmed")))
                .optional().orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
        if (!"completed".equals(order.status()) || !order.confirmed()) {
            throw invalidState("Completion must be confirmed before payment");
        }
        Integer amount = null;
        if (order.approvedCount() > 0) amount = order.approvedTotal();
        else if ("fixed".equals(order.priceType())) amount = order.priceFrom();
        if (amount == null || amount <= 0) {
            throw invalidState("Order has no payable amount");
        }
        Optional<IntentView> active = intents.active(orderId);
        if (active.isPresent()) return new Created(active.get(), false);

        if (intents.alreadyPaid(orderId)) throw invalidState("Order already paid");
        UUID id = UUID.randomUUID();
        // Commission is snapshot on the intent at creation: later config changes never rewrite history.
        var rate = CommissionRules.resolve(jdbc, orderId, commissionBps);
        int commission = SettlementLedger.commissionFor(amount, rate.bps());
        PaymentProvider.Outcome outcome = provider.create(new PaymentProvider.IntentDraft(id, orderId, consumer, amount, commission));
        jdbc.sql("""
                            INSERT INTO payment_intent(id, order_id, consumer_subject, provider, provider_ref, amount_tenge,
                                                       commission_tenge, status, idempotency_key, pricing_model, commission_bps, settlement_partner_id, commission_revision)
                            VALUES (:id, :order, :c, :provider, :ref, :amount, :commission, 'created', :key, 2, :bps, :partner, :revision)
                            """)
                    .param("id", id).param("order", orderId).param("c", consumer).param("provider", provider.id())
                    .param("ref", outcome.providerRef()).param("amount", amount).param("commission", commission).param("bps", rate.bps()).param("revision", rate.revision())
                    .param("partner", ledger.partnerOf(orderId)).param("key", key).update();
        intents.event(id, "payment.created", "{\"provider\":" + jsonValue(provider.id()) + ",\"amountTenge\":" + amount + "}");
        return new Created(intents.viewById(id), true);
    }

    @Transactional
    public IntentView confirm(String consumer, UUID intentId, UUID methodId, String scenario) {
        requireProvider();
        if (scenario != null && !SCENARIOS.contains(scenario)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown scenario");
        }
        IntentRow in = intents.ownedIntent(consumer, intentId)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (!"created".equals(in.status()) && !"processing".equals(in.status())) {
            throw invalidState("Payment cannot be confirmed in its current state");
        }
        ensureSeedMethods(consumer);
        MethodRow method = resolveMethod(consumer, methodId);
        PaymentProvider.Outcome outcome = provider.confirm(new PaymentProvider.ConfirmRequest(in.draft(), method.brand(), method.last4(), scenario));
        jdbc.sql("UPDATE payment_intent SET status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("st", outcome.status()).param("id", intentId).update();
        intents.event(intentId, "payment." + outcome.status(),
                "{\"provider\":" + jsonValue(provider.id()) + ",\"code\":" + jsonValue(outcome.code()) + ",\"scenario\":" + jsonValue(scenario) + "}");
        if ("succeeded".equals(outcome.status())) ledger.recordSettlement(in);
        return intents.viewById(intentId);
    }

    @Transactional
    public IntentView cancel(String consumer, UUID intentId) {
        IntentRow in = intents.ownedIntent(consumer, intentId)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (!"created".equals(in.status()) && !"processing".equals(in.status())) {
            throw invalidState("Payment cannot be cancelled in its current state");
        }
        PaymentProvider.Outcome outcome = provider.cancel(in.draft());
        jdbc.sql("UPDATE payment_intent SET status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("st", outcome.status()).param("id", intentId).update();
        intents.event(intentId, "payment.cancelled", "{\"provider\":" + jsonValue(provider.id()) + "}");
        return intents.viewById(intentId);
    }

    @Transactional(readOnly = true)
    public List<IntentView> mine(String consumer) {
        return intents.mine(consumer);
    }

    @Transactional(readOnly = true)
    public IntentView orderPayment(String consumer, UUID orderId) {
        return intents.orderPayment(consumer, orderId);
    }

    // ---- methods ---------------------------------------------------------------------------------------------------

    private void ensureSeedMethods(String consumer) {
        if (!"mock".equals(provider.id())) return;
        long count = jdbc.sql("SELECT count(*) FROM payment_method WHERE consumer_subject = :c")
                .param("c", consumer).query(Long.class).optional().orElse(0L);
        if (count > 0) return;
        Object[][] seeds = {{"Kaspi.kz", "4587", true}, {"Halyk Bank", "1123", false}, {"Банковская карта", "0002", false}};
        for (Object[] s : seeds) {
            jdbc.sql("INSERT INTO payment_method(id, consumer_subject, provider, brand, last4, is_default) VALUES (:id, :c, 'mock', :brand, :last4, :def)")
                    .param("id", UUID.randomUUID()).param("c", consumer).param("brand", s[0]).param("last4", s[1]).param("def", s[2]).update();
        }
    }

    private MethodRow resolveMethod(String consumer, UUID methodId) {
        if (methodId != null) {
            return jdbc.sql("SELECT id, brand, last4 FROM payment_method WHERE id = :id AND consumer_subject = :c")
                    .param("id", methodId).param("c", consumer)
                    .query((rs, n) -> new MethodRow(rs.getObject("id", UUID.class), rs.getString("brand"), rs.getString("last4")))
                    .optional().orElseThrow(() -> notFound("payment_method_not_found", "Payment method not found"));
        }
        return jdbc.sql("""
                        SELECT id, brand, last4 FROM payment_method WHERE consumer_subject = :c
                        ORDER BY is_default DESC, created_at LIMIT 1
                        """)
                .param("c", consumer)
                .query((rs, n) -> new MethodRow(rs.getObject("id", UUID.class), rs.getString("brand"), rs.getString("last4")))
                .optional().orElseThrow(() -> notFound("payment_method_not_found", "No payment method available"));
    }

    @Transactional
    public List<MethodView> methods(String consumer) {
        ensureSeedMethods(consumer);
        return jdbc.sql("""
                        SELECT id, provider, brand, last4, is_default FROM payment_method
                        WHERE consumer_subject = :c ORDER BY is_default DESC, created_at
                        """)
                .param("c", consumer)
                .query((rs, n) -> new MethodView(rs.getObject("id", UUID.class), rs.getString("provider"), rs.getString("brand"),
                        rs.getString("last4"), rs.getBoolean("is_default")))
                .list();
    }

    @Transactional
    public MethodView createMethod(String consumer, String brand, String last4) {
        requireProvider();
        ensureSeedMethods(consumer);
        long count = jdbc.sql("SELECT count(*) FROM payment_method WHERE consumer_subject = :c")
                .param("c", consumer).query(Long.class).optional().orElse(0L);
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO payment_method(id, consumer_subject, provider, brand, last4, is_default) VALUES (:id, :c, :p, :brand, :last4, :def)")
                .param("id", id).param("c", consumer).param("p", provider.id()).param("brand", brand.strip())
                .param("last4", last4).param("def", count == 0).update();
        return jdbc.sql("SELECT id, provider, brand, last4, is_default FROM payment_method WHERE id = :id")
                .param("id", id)
                .query((rs, n) -> new MethodView(rs.getObject("id", UUID.class), rs.getString("provider"), rs.getString("brand"),
                        rs.getString("last4"), rs.getBoolean("is_default")))
                .optional().orElseThrow(() -> notFound("payment_method_not_found", "Payment method not found"));
    }

    @Transactional
    public void deleteMethod(String consumer, UUID methodId) {
        int updated = jdbc.sql("DELETE FROM payment_method WHERE id = :id AND consumer_subject = :c")
                .param("id", methodId).param("c", consumer).update();
        if (updated == 0) throw notFound("payment_method_not_found", "Payment method not found");
    }
}
