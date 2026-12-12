package com.zangar.homeservices.payments;

import com.zangar.homeservices.web.ApiException;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DataIntegrityViolationException;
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

    public record IntentView(UUID id, UUID orderId, String orderNumber, String status, int amountTenge,
                             int commissionTenge, int refundedTenge, String provider, String currency, String createdAt) {}

    public record MethodView(UUID id, String provider, String brand, String last4, boolean isDefault) {}

    public record Created(IntentView view, boolean created) {}

    private record IntentRow(UUID id, UUID orderId, String consumer, String provider, String providerRef,
                             int amount, int commission, int refunded, String status, String currency, String idempotencyKey) {}

    private record MethodRow(UUID id, String brand, String last4) {}

    private record OrderAmount(String status, String priceType, Integer priceFrom, int approvedTotal, int approvedCount, boolean confirmed) {}

    private static final Set<String> SCENARIOS = Set.of("declined", "pending", "timeout");

    private static final String VIEW_SELECT = """
            SELECT pi.id, pi.order_id, b.order_number, pi.status, pi.amount_tenge, pi.commission_tenge,
                   pi.refunded_tenge, pi.provider, pi.currency, pi.created_at
            FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id
            """;

    private static final String RAW_SELECT = """
            SELECT pi.id, pi.order_id, pi.consumer_subject, pi.provider, pi.provider_ref, pi.amount_tenge,
                   pi.commission_tenge, pi.refunded_tenge, pi.status, pi.currency, pi.idempotency_key
            FROM payment_intent pi
            """;

    private final JdbcClient jdbc;
    private final PaymentProvider provider;

    PaymentsService(JdbcClient jdbc, PaymentProvider provider) {
        this.jdbc = jdbc;
        this.provider = provider;
    }

    private static IntentView view(ResultSet rs, int n) throws SQLException {
        OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
        return new IntentView(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("order_number"),
                rs.getString("status"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"), rs.getInt("refunded_tenge"),
                rs.getString("provider"), rs.getString("currency"), created == null ? null : created.toString());
    }

    private static IntentRow raw(ResultSet rs, int n) throws SQLException {
        return new IntentRow(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("consumer_subject"),
                rs.getString("provider"), rs.getString("provider_ref"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"),
                rs.getInt("refunded_tenge"), rs.getString("status"), rs.getString("currency"), rs.getString("idempotency_key"));
    }

    private static ApiException notFound(String code, String message) {
        return new ApiException(HttpStatus.NOT_FOUND, code, message);
    }

    private static ApiException invalidState(String message) {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", message);
    }

    private static String jsonValue(String v) {
        return v == null ? "null" : "\"" + v.replace("\\", "\\\\").replace("\"", "\\\"") + "\"";
    }

    private void event(UUID intentId, String type, String payload) {
        jdbc.sql("INSERT INTO payment_event(id, intent_id, type, payload) VALUES (:id, :intent, :type, CAST(:payload AS jsonb))")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("type", type).param("payload", payload).update();
    }

    private Optional<IntentView> viewWhere(String where, String param, Object value) {
        return jdbc.sql(VIEW_SELECT + where).param(param, value).query(PaymentsService::view).optional();
    }

    private IntentView viewById(UUID id) {
        return viewWhere("WHERE pi.id = :v", "v", id)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    private Optional<IntentRow> ownedIntent(String consumer, UUID id) {
        return jdbc.sql(RAW_SELECT + "WHERE pi.id = :id AND pi.consumer_subject = :c")
                .param("id", id).param("c", consumer).query(PaymentsService::raw).optional();
    }

    private PaymentProvider.IntentDraft draft(IntentRow in) {
        return new PaymentProvider.IntentDraft(in.id(), in.orderId(), in.consumer(), in.amount(), in.commission());
    }

    private void requireProvider() {
        if ("none".equals(provider.id())) throw NonePaymentProvider.unavailable();
    }

    // ---- intents ---------------------------------------------------------------------------------------------------

    @Transactional
    public Created createIntent(String consumer, UUID orderId, String idempotencyKey) {
        requireProvider();
        String key = idempotencyKey == null || idempotencyKey.isBlank() ? null : idempotencyKey.strip();
        if (key != null) {
            Optional<IntentView> replay = jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c AND pi.idempotency_key = :k")
                    .param("c", consumer).param("k", key).query(PaymentsService::view).optional();
            if (replay.isPresent()) return new Created(replay.get(), false);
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
        Optional<IntentView> active = viewWhere("WHERE pi.order_id = :v AND pi.status IN ('created', 'processing')", "v", orderId);
        if (active.isPresent()) return new Created(active.get(), false);

        UUID id = UUID.randomUUID();
        PaymentProvider.Outcome outcome = provider.create(new PaymentProvider.IntentDraft(id, orderId, consumer, amount, 0));
        try {
            jdbc.sql("""
                            INSERT INTO payment_intent(id, order_id, consumer_subject, provider, provider_ref, amount_tenge,
                                                       commission_tenge, status, idempotency_key)
                            VALUES (:id, :order, :c, :provider, :ref, :amount, 0, 'created', :key)
                            """)
                    .param("id", id).param("order", orderId).param("c", consumer).param("provider", provider.id())
                    .param("ref", outcome.providerRef()).param("amount", amount).param("key", key).update();
        } catch (DataIntegrityViolationException e) {
            // A concurrent create won one of the unique indexes: replay that intent instead of failing.
            Optional<IntentView> raced = key == null ? Optional.empty()
                    : jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c AND pi.idempotency_key = :k")
                            .param("c", consumer).param("k", key).query(PaymentsService::view).optional();
            if (raced.isEmpty()) raced = viewWhere("WHERE pi.order_id = :v AND pi.status IN ('created', 'processing')", "v", orderId);
            if (raced.isPresent()) return new Created(raced.get(), false);
            throw e;
        }
        event(id, "payment.created", "{\"provider\":" + jsonValue(provider.id()) + ",\"amountTenge\":" + amount + "}");
        return new Created(viewById(id), true);
    }

    @Transactional
    public IntentView confirm(String consumer, UUID intentId, UUID methodId, String scenario) {
        requireProvider();
        if (scenario != null && !SCENARIOS.contains(scenario)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown scenario");
        }
        IntentRow in = ownedIntent(consumer, intentId)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (!"created".equals(in.status()) && !"processing".equals(in.status())) {
            throw invalidState("Payment cannot be confirmed in its current state");
        }
        ensureSeedMethods(consumer);
        MethodRow method = resolveMethod(consumer, methodId);
        PaymentProvider.Outcome outcome = provider.confirm(new PaymentProvider.ConfirmRequest(draft(in), method.brand(), method.last4(), scenario));
        jdbc.sql("UPDATE payment_intent SET status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("st", outcome.status()).param("id", intentId).update();
        event(intentId, "payment." + outcome.status(),
                "{\"provider\":" + jsonValue(provider.id()) + ",\"code\":" + jsonValue(outcome.code()) + ",\"scenario\":" + jsonValue(scenario) + "}");
        return viewById(intentId);
    }

    @Transactional
    public IntentView cancel(String consumer, UUID intentId) {
        IntentRow in = ownedIntent(consumer, intentId)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (!"created".equals(in.status()) && !"processing".equals(in.status())) {
            throw invalidState("Payment cannot be cancelled in its current state");
        }
        PaymentProvider.Outcome outcome = provider.cancel(draft(in));
        jdbc.sql("UPDATE payment_intent SET status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("st", outcome.status()).param("id", intentId).update();
        event(intentId, "payment.cancelled", "{\"provider\":" + jsonValue(provider.id()) + "}");
        return viewById(intentId);
    }

    @Transactional(readOnly = true)
    public List<IntentView> mine(String consumer) {
        return jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c ORDER BY pi.created_at DESC LIMIT 100")
                .param("c", consumer).query(PaymentsService::view).list();
    }

    @Transactional(readOnly = true)
    public IntentView orderPayment(String consumer, UUID orderId) {
        boolean owned = jdbc.sql("SELECT 1 FROM booking_request WHERE id = :id AND consumer_subject = :c")
                .param("id", orderId).param("c", consumer).query(Integer.class).optional().isPresent();
        if (!owned) throw notFound("booking_not_found", "Booking request not found");
        return viewWhere("WHERE pi.order_id = :v ORDER BY pi.created_at DESC LIMIT 1", "v", orderId)
                .orElseThrow(() -> notFound("payment_not_found", "No payment for this order yet"));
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

    // ---- control refunds ---------------------------------------------------------------------------------------------

    @Transactional
    public IntentView refund(UUID intentId, Integer amountTenge) {
        IntentRow in = jdbc.sql(RAW_SELECT + "WHERE pi.id = :id")
                .param("id", intentId).query(PaymentsService::raw).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (!"succeeded".equals(in.status()) && !"partially_refunded".equals(in.status())) {
            throw invalidState("Only a succeeded payment can be refunded");
        }
        int remaining = in.amount() - in.refunded();
        int amount = amountTenge == null ? remaining : amountTenge;
        if (amount < 1 || amount > remaining) {
            throw invalidState("Refund exceeds the charged amount");
        }
        provider.refund(draft(in), amount);
        int refunded = in.refunded() + amount;
        String status = refunded == in.amount() ? "refunded" : "partially_refunded";
        jdbc.sql("UPDATE payment_intent SET refunded_tenge = :r, status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("r", refunded).param("st", status).param("id", intentId).update();
        event(intentId, "payment.refunded", "{\"provider\":" + jsonValue(provider.id()) + ",\"amountTenge\":" + amount + "}");
        return viewById(intentId);
    }
}
