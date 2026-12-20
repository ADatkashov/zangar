package com.zangar.homeservices.payments;

import com.zangar.homeservices.web.ApiException;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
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

    public record SettlementEntryView(UUID id, String kind, int amountTenge, UUID partnerId, String provider, String createdAt) {}

    /** Control's payments list row: intent facts joined to its order/partner (never the consumer subject). */
    public record ControlPaymentView(UUID intentId, UUID orderId, String orderNumber, String serviceTitle,
                                     String partnerName, String status, String provider,
                                     int amountTenge, int commissionTenge, int refundedTenge,
                                     String currency, String createdAt) {}

    /** Control's per-partner settlement accrual (slots 064-065): simulated ledger legs, NOT paid-out transfers. */
    public record ControlPayoutView(UUID partnerId, String partnerName, long payableTenge, long clawbackTenge,
                                    long netTenge, long legs, String lastAt) {}

    /** One settlement leg of a partner accrual with its order number (slot 065 details). */
    public record PayoutLegView(UUID id, String kind, int amountTenge, String provider, String createdAt,
                                UUID intentId, String orderNumber) {}

    /** Simulated settlement for one intent: legs plus the net amounts they sum to (see PAYMENTS.md). */
    public record SettlementView(UUID intentId, String status, String provider, int amountTenge, int commissionTenge,
                                 int refundedTenge, int partnerPayableTenge, int platformCommissionTenge,
                                 List<SettlementEntryView> entries) {}

    /**
     * Partner finance summary over the settlement ledger the service itself wrote: payable legs minus
     * clawback legs (refunds). "Today" is the Asia/Almaty calendar day of the leg (the business timezone
     * the slot grid already uses). Simulated accounting only until a real PSP settles for real (see
     * PAYMENTS.md); the amounts are always sums over stored legs, never client-supplied.
     */
    public record PartnerFinanceView(String currency, long todayRevenueTenge, long totalPayableTenge,
                                     long succeededPayments, long refundedTenge, Long todayAverageTenge) {}

    private record IntentRow(UUID id, UUID orderId, String consumer, String provider, String providerRef,
                             int amount, int commission, int refunded, String status, String currency, String idempotencyKey, Integer bps, UUID partner) {}

    private record MethodRow(UUID id, String brand, String last4) {}

    private record OrderAmount(String status, String priceType, Integer priceFrom, int approvedTotal, int approvedCount, boolean confirmed) {}

    private static final Set<String> SCENARIOS = Set.of("declined", "pending", "timeout");

    private static final String VIEW_SELECT = """
            SELECT pi.id, pi.order_id, b.order_number, pi.status, pi.amount_tenge, 0 AS commission_tenge,
                   pi.refunded_tenge, pi.provider, pi.currency, pi.created_at
            FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id
            """;

    private static final String RAW_SELECT = """
            SELECT pi.id, pi.order_id, pi.consumer_subject, pi.provider, pi.provider_ref, pi.amount_tenge,
                   pi.commission_tenge, pi.refunded_tenge, pi.status, pi.currency, pi.idempotency_key, pi.commission_bps, pi.settlement_partner_id
            FROM payment_intent pi
            """;

    private final JdbcClient jdbc;
    private final PaymentProvider provider;
    private final int commissionBps;
    private final String webhookSecret;
    private final tools.jackson.databind.ObjectMapper json;
    private final ApplicationEventPublisher events;

    PaymentsService(JdbcClient jdbc, PaymentProvider provider,
                    @Value("${zangar.payments.commission-bps:0}") int commissionBps,
                    @Value("${zangar.payments.webhook-secret:}") String webhookSecret,
                    tools.jackson.databind.ObjectMapper json,
                    ApplicationEventPublisher events) {
        if (commissionBps < 0 || commissionBps > 10_000) {
            throw new IllegalStateException("zangar.payments.commission-bps must be between 0 and 10000");
        }
        this.jdbc = jdbc;
        this.provider = provider;
        this.commissionBps = commissionBps;
        this.webhookSecret = webhookSecret == null ? "" : webhookSecret;
        this.json = json;
        this.events = events;
    }

    /** Platform commission for an intent: bps of the order amount, half-up to whole tenge. */
    static int commissionFor(int amountTenge, int commissionBps) {
        return (int) (((long) amountTenge * commissionBps + 5_000) / 10_000);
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
                rs.getInt("refunded_tenge"), rs.getString("status"), rs.getString("currency"), rs.getString("idempotency_key"),
                (Integer) rs.getObject("commission_bps"), rs.getObject("settlement_partner_id", UUID.class));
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
        event(intentId, type, payload, null);
    }

    private void event(UUID intentId, String type, String payload, String providerEventId) {
        jdbc.sql("INSERT INTO payment_event(id, intent_id, type, payload, provider_event_id) VALUES (:id, :intent, :type, CAST(:payload AS jsonb), :eventId)")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("type", type).param("payload", payload)
                .param("eventId", providerEventId).update();
    }

    private UUID partnerOf(UUID orderId) {
        return jdbc.sql("SELECT partner_id FROM booking_request WHERE id = :id")
                .param("id", orderId).query(UUID.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
    }

    private UUID recipient(IntentRow in) {
        return in.partner() == null ? partnerOf(in.orderId()) : in.partner();
    }

    private void reverseSettlement(IntentRow in, int amount) {
        int before = in.amount() - in.refunded();
        int reversal = in.bps() == null ? 0 :
                commissionFor(before, in.bps()) - commissionFor(before - amount, in.bps());
        if (amount > reversal) settlementLeg(in.id(), recipient(in), "partner_clawback", amount - reversal);
        if (reversal > 0) settlementLeg(in.id(), null, "commission_reversal", reversal);
    }

    private void settlementLeg(UUID intentId, UUID partnerId, String kind, int amountTenge) {
        jdbc.sql("INSERT INTO payment_settlement(id, intent_id, partner_id, kind, amount_tenge, provider) VALUES (:id, :intent, :partner, :kind, :amount, :provider)")
                .param("id", UUID.randomUUID()).param("intent", intentId).param("partner", partnerId)
                .param("kind", kind).param("amount", amountTenge).param("provider", provider.id()).update();
    }

    /**
     * Records the settlement legs for a newly succeeded intent, once: the partner's payable leg (the
     * order amount) and, when configured, the platform commission leg. Simulated accounting only --
     * a real payout is executed by the PSP/bank outside this ledger (see PAYMENTS.md).
     */
    private void recordSettlement(IntentRow in) {
        boolean exists = jdbc.sql("SELECT 1 FROM payment_settlement WHERE intent_id = :i AND kind = 'partner_payable'")
                .param("i", in.id()).query(Integer.class).optional().isPresent();
        if (exists) return;
        settlementLeg(in.id(), recipient(in), "partner_payable", in.amount() - (in.bps() == null ? 0 : in.commission()));
        if (in.commission() > 0) {
            settlementLeg(in.id(), null, "platform_commission", in.commission());
        }
        // Observers (e.g. marketing referral) react after this transaction commits; they can never fail the payment.
        events.publishEvent(new OrderPaid(in.orderId()));
    }

    private Optional<IntentView> viewWhere(String where, String param, Object value) {
        return jdbc.sql(VIEW_SELECT + where).param(param, value).query(PaymentsService::view).optional();
    }

    private IntentView viewById(UUID id) {
        return viewWhere("WHERE pi.id = :v", "v", id)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    private Optional<IntentRow> ownedIntent(String consumer, UUID id) {
        return jdbc.sql(RAW_SELECT + "WHERE pi.id = :id AND pi.consumer_subject = :c FOR UPDATE")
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
        jdbc.sql("SELECT id FROM booking_request WHERE id = :id AND consumer_subject = :c FOR UPDATE")
                .param("id", orderId).param("c", consumer).query(UUID.class).optional()
                .orElseThrow(() -> notFound("booking_not_found", "Booking request not found"));
        if (key != null) {
            jdbc.sql("SELECT pg_advisory_xact_lock(hashtextextended(:lockKey, 43))")
                    .param("lockKey",consumer + "/" + key).query((rs,n) -> true).single();
            Optional<IntentView> replay = jdbc.sql(VIEW_SELECT + "WHERE pi.consumer_subject = :c AND pi.idempotency_key = :k")
                    .param("c", consumer).param("k", key).query(PaymentsService::view).optional();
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
        Optional<IntentView> active = viewWhere("WHERE pi.order_id = :v AND pi.status IN ('created', 'processing')", "v", orderId);
        if (active.isPresent()) return new Created(active.get(), false);

        if (viewWhere("WHERE pi.order_id = :v AND pi.status IN ('succeeded','partially_refunded','refunded') LIMIT 1",
                "v", orderId).isPresent()) throw invalidState("Order already paid");
        UUID id = UUID.randomUUID();
        // Commission is snapshot on the intent at creation: later config changes never rewrite history.
        var rate = CommissionRules.resolve(jdbc, orderId, commissionBps);
        int commission = commissionFor(amount, rate.bps());
        PaymentProvider.Outcome outcome = provider.create(new PaymentProvider.IntentDraft(id, orderId, consumer, amount, commission));
        jdbc.sql("""
                            INSERT INTO payment_intent(id, order_id, consumer_subject, provider, provider_ref, amount_tenge,
                                                       commission_tenge, status, idempotency_key, pricing_model, commission_bps, settlement_partner_id, commission_revision)
                            VALUES (:id, :order, :c, :provider, :ref, :amount, :commission, 'created', :key, 2, :bps, :partner, :revision)
                            """)
                    .param("id", id).param("order", orderId).param("c", consumer).param("provider", provider.id())
                    .param("ref", outcome.providerRef()).param("amount", amount).param("commission", commission).param("bps", rate.bps()).param("revision", rate.revision())
                    .param("partner", partnerOf(orderId)).param("key", key).update();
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
        if ("succeeded".equals(outcome.status())) recordSettlement(in);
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
    public IntentView refund(UUID intentId, Integer amountTenge, UUID key, String actor) {
        IntentRow in = jdbc.sql(RAW_SELECT + "WHERE pi.id = :id FOR UPDATE")
                .param("id", intentId).query(PaymentsService::raw).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (key != null) {
            var prior = jdbc.sql("""
                    SELECT coalesce((payload->>'requested')::integer, -1)
                    FROM payment_event WHERE intent_id = :id AND refund_key = :key
                    """).param("id", intentId).param("key", key).query(Integer.class).optional();
            if (prior.isPresent()) {
                if (prior.get() != (amountTenge == null ? -1 : amountTenge.intValue()))
                    throw invalidState("Refund key reused with a different amount");
                return viewById(intentId);
            }
        }
        if (!"succeeded".equals(in.status()) && !"partially_refunded".equals(in.status())) {
            throw invalidState("Only a succeeded payment can be refunded");
        }
        int remaining = in.amount() - in.refunded();
        int amount = amountTenge == null ? remaining : amountTenge;
        if (amount < 1 || amount > remaining) {
            throw invalidState("Refund exceeds the charged amount");
        }
        if (!"refunded".equals(provider.refund(draft(in), amount).status())) throw invalidState("Refund not confirmed");
        int refunded = in.refunded() + amount;
        String status = refunded == in.amount() ? "refunded" : "partially_refunded";
        jdbc.sql("UPDATE payment_intent SET refunded_tenge = :r, status = :st, updated_at = current_timestamp WHERE id = :id")
                .param("r", refunded).param("st", status).param("id", intentId).update();
        jdbc.sql("""
                INSERT INTO payment_event(id, intent_id, type, refund_key, payload)
                VALUES (:id, :intent, 'payment.refunded', :key,
                        jsonb_build_object('provider', CAST(:provider AS text), 'amountTenge', CAST(:amount AS integer),
                                           'requested', CAST(:requested AS integer), 'actor', CAST(:actor AS text)))
                """).param("id", UUID.randomUUID()).param("intent", intentId).param("key", key)
                .param("provider", provider.id()).param("amount", amount).param("requested", amountTenge)
                .param("actor", actor).update();
        reverseSettlement(in, amount);
        return viewById(intentId);
    }

    /** Control's payments list: every intent newest first, capped; consumer identity never leaves the service. */
    @Transactional(readOnly = true)
    public List<ControlPaymentView> controlPayments() {
        return jdbc.sql("""
                        SELECT pi.id, pi.order_id, b.order_number, o.title, p.name, pi.status, pi.provider,
                               pi.amount_tenge, pi.commission_tenge, pi.refunded_tenge, pi.currency, pi.created_at
                        FROM payment_intent pi
                        JOIN booking_request b ON b.id = pi.order_id
                        JOIN service_offer o ON o.id = b.offer_id
                        JOIN partner p ON p.id = b.partner_id
                        ORDER BY pi.created_at DESC, pi.id DESC LIMIT 500""")
                .query((rs, n) -> {
                    OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
                    return new ControlPaymentView(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                            rs.getString(3), rs.getString(4), rs.getString(5), rs.getString(6), rs.getString(7),
                            rs.getInt(8), rs.getInt(9), rs.getInt(10), rs.getString(11),
                            created == null ? null : created.toString());
                }).list();
    }

    /** Per-partner accruals from the settlement ledger (payable minus clawbacks), largest net first. */
    @Transactional(readOnly = true)
    public List<ControlPayoutView> controlPayouts(UUID partnerId) {
        return jdbc.sql("""
                        SELECT s.partner_id, p.name,
                               sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable'),
                               sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'),
                               count(*), max(s.created_at)
                        FROM payment_settlement s JOIN partner p ON p.id = s.partner_id
                        WHERE s.kind IN ('partner_payable', 'partner_clawback')
                          AND (CAST(:partner AS uuid) IS NULL OR s.partner_id = :partner)
                        GROUP BY s.partner_id, p.name
                        ORDER BY (sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_payable')
                                  - coalesce(sum(s.amount_tenge) FILTER (WHERE s.kind = 'partner_clawback'), 0)) DESC,
                                 p.name LIMIT 500""")
                .param("partner", partnerId)
                .query((rs, n) -> {
                    long payable = rs.getLong(3);
                    long clawback = rs.getLong(4);
                    OffsetDateTime last = rs.getObject(6, OffsetDateTime.class);
                    return new ControlPayoutView(rs.getObject(1, UUID.class), rs.getString(2),
                            payable, clawback, payable - clawback, rs.getLong(5),
                            last == null ? null : last.toString());
                }).list();
    }

    /** Accrual legs of one partner, newest first (slot 065 details). */
    @Transactional(readOnly = true)
    public List<PayoutLegView> controlPayoutLegs(UUID partnerId) {
        return jdbc.sql("""
                        SELECT s.id, s.kind, s.amount_tenge, s.provider, s.created_at, s.intent_id, b.order_number
                        FROM payment_settlement s
                        JOIN payment_intent pi ON pi.id = s.intent_id
                        JOIN booking_request b ON b.id = pi.order_id
                        WHERE s.partner_id = :p AND s.kind IN ('partner_payable', 'partner_clawback')
                        ORDER BY s.created_at DESC, s.id DESC LIMIT 200""")
                .param("p", partnerId)
                .query((rs, n) -> {
                    OffsetDateTime created = rs.getObject(5, OffsetDateTime.class);
                    return new PayoutLegView(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3),
                            rs.getString(4), created == null ? null : created.toString(),
                            rs.getObject(6, UUID.class), rs.getString(7));
                }).list();
    }

    // ---- settlement view (Control) -----------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public SettlementView settlement(UUID intentId) {
        IntentRow in = jdbc.sql(RAW_SELECT + "WHERE pi.id = :id")
                .param("id", intentId).query(PaymentsService::raw).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        List<SettlementEntryView> entries = jdbc.sql("""
                        SELECT id, kind, amount_tenge, partner_id, provider, created_at FROM payment_settlement
                        WHERE intent_id = :i ORDER BY created_at,
                            CASE kind WHEN 'partner_payable' THEN 0 WHEN 'platform_commission' THEN 1 ELSE 2 END, created_at
                        """)
                .param("i", intentId)
                .query((rs, n) -> {
                    OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
                    return new SettlementEntryView(rs.getObject("id", UUID.class), rs.getString("kind"), rs.getInt("amount_tenge"),
                            rs.getObject("partner_id", UUID.class), rs.getString("provider"),
                            created == null ? null : created.toString());
                }).list();
        int payable = 0;
        int commission = 0;
        for (SettlementEntryView e : entries) {
            switch (e.kind()) {
                case "partner_payable" -> payable += e.amountTenge();
                case "partner_clawback" -> payable -= e.amountTenge();
                case "commission_reversal" -> commission -= e.amountTenge();
                case "platform_commission" -> commission += e.amountTenge();
                default -> { }
            }
        }
        return new SettlementView(in.id(), in.status(), in.provider(), in.amount(), in.commission(), in.refunded(),
                payable, commission, entries);
    }

    // ---- partner finance summary -----------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public PartnerFinanceView partnerFinance(String subject) {
        UUID partnerId = com.zangar.homeservices.security.PartnerAccess.require(jdbc, subject,
                com.zangar.homeservices.security.Permission.FINANCE_READ);
        return jdbc.sql("""
                WITH captures AS (
                  SELECT s.intent_id, i.amount_tenge, i.refunded_tenge, s.created_at
                  FROM payment_settlement s JOIN payment_intent i ON i.id=s.intent_id
                  WHERE s.partner_id=:p AND s.kind='partner_payable'
                ), totals AS (
                  SELECT count(*) AS payments, coalesce(sum(refunded_tenge),0) AS refunds,
                         round(avg(amount_tenge) FILTER (WHERE (created_at AT TIME ZONE 'Asia/Almaty')::date
                              = (now() AT TIME ZONE 'Asia/Almaty')::date))::bigint AS average
                  FROM captures
                ), legs AS (
                  SELECT created_at, CASE kind WHEN 'partner_payable' THEN amount_tenge
                                           WHEN 'partner_clawback' THEN -amount_tenge END AS amount
                  FROM payment_settlement WHERE partner_id=:p
                )
                SELECT payments, refunds, average,
                       (SELECT coalesce(sum(amount),0) FROM legs) AS payable,
                       (SELECT coalesce(sum(amount),0) FROM legs WHERE (created_at AT TIME ZONE 'Asia/Almaty')::date
                            = (now() AT TIME ZONE 'Asia/Almaty')::date) AS today
                FROM totals
                """).param("p", partnerId).query((rs,n) ->
                        new PartnerFinanceView("KZT",rs.getLong("today"),rs.getLong("payable"),
                                rs.getLong("payments"),rs.getLong("refunds"),(Long)rs.getObject("average"))).single();
    }

    // ---- signed provider webhooks ------------------------------------------------------------------------------------
    //
    // Normalized payload (each PSP adapter maps its own callbacks onto this shape):
    //   {"eventId":"...","type":"payment.succeeded|failed|cancelled|processing|refunded|chargeback",
    //    "providerRef":"<provider reference>","amountTenge":<order amount, or refund amount for refunded>,
    //    "commissionTenge":<optional, must match the intent>}
    // Amounts are verified against the stored intent; an already-recorded eventId is a no-op replay.

    @Transactional
    public IntentView applyWebhook(String providerId, String signatureHeader, String rawBody) {
        if (webhookSecret.isBlank()) {
            throw new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "payment_webhook_not_configured",
                    "Payment webhooks are not configured");
        }
        if (!PaymentWebhookSignature.verify(webhookSecret, signatureHeader, rawBody,
                java.time.Instant.now().getEpochSecond())) {
            throw new ApiException(HttpStatus.UNAUTHORIZED, "invalid_signature", "Invalid webhook signature");
        }
        if (!providerId.equals(provider.id()) || "none".equals(provider.id())) {
            throw notFound("payment_not_found", "Payment not found");
        }
        final tools.jackson.databind.JsonNode body;
        try {
            body = json.readTree(rawBody);
        } catch (Exception e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Malformed webhook payload");
        }
        String eventId = text(body, "eventId");
        String type = text(body, "type");
        String providerRef = text(body, "providerRef");
        if (eventId == null || type == null || providerRef == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Webhook payload misses eventId, type or providerRef");
        }
        IntentRow in = jdbc.sql(RAW_SELECT + "WHERE pi.provider = :p AND pi.provider_ref = :r FOR UPDATE")
                .param("p", providerId).param("r", providerRef).query(PaymentsService::raw).optional()
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        var seen = jdbc.sql("""
                SELECT intent_id=:id AND type=:type AND payload=CAST(:body AS jsonb)
                FROM payment_event WHERE provider_event_id=:e
                """).param("id",in.id()).param("type",type).param("body",rawBody)
                .param("e",eventId).query(Boolean.class).optional();
        if (seen.isPresent()) {
            if (!seen.get()) throw invalidState("Provider event ID reused with different data");
            return viewById(in.id());
        }
        Integer amount = body.hasNonNull("amountTenge") ? money(body.get("amountTenge")) : null;
        Integer commission = body.hasNonNull("commissionTenge") ? money(body.get("commissionTenge")) : null;
        if (commission != null && commission != in.commission()) {
            throw invalidState("Webhook commission does not match the intent");
        }
        switch (type) {
            case "payment.succeeded" -> {
                if (amount == null) throw invalidState("Missing captured amount");
                requireAmount(in, amount);
                if ("succeeded".equals(in.status()) || in.status().startsWith("partially") || "refunded".equals(in.status())) {
                    // Already settled (e.g. synchronous confirm won the race): record the event, change nothing.
                } else if ("created".equals(in.status()) || "processing".equals(in.status())) {
                    jdbc.sql("UPDATE payment_intent SET status = 'succeeded', updated_at = current_timestamp WHERE id = :id")
                            .param("id", in.id()).update();
                    recordSettlement(in);
                } else {
                    throw invalidState("Payment cannot succeed in its current state");
                }
            }
            case "payment.failed" -> {
                requireAmount(in, amount);
                if ("created".equals(in.status()) || "processing".equals(in.status())) {
                    jdbc.sql("UPDATE payment_intent SET status = 'failed', updated_at = current_timestamp WHERE id = :id")
                            .param("id", in.id()).update();
                } else if (!"failed".equals(in.status())) {
                    throw invalidState("Payment cannot fail in its current state");
                }
            }
            case "payment.cancelled" -> {
                requireAmount(in, amount);
                if ("created".equals(in.status()) || "processing".equals(in.status())) {
                    jdbc.sql("UPDATE payment_intent SET status = 'cancelled', updated_at = current_timestamp WHERE id = :id")
                            .param("id", in.id()).update();
                } else if (!"cancelled".equals(in.status())) {
                    throw invalidState("Payment cannot be cancelled in its current state");
                }
            }
            case "payment.processing" -> {
                requireAmount(in, amount);
                if ("created".equals(in.status())) {
                    jdbc.sql("UPDATE payment_intent SET status = 'processing', updated_at = current_timestamp WHERE id = :id")
                            .param("id", in.id()).update();
                } else if (!"processing".equals(in.status()) && !"succeeded".equals(in.status())) {
                    throw invalidState("Payment cannot move to processing in its current state");
                }
            }
            case "settlement.transferred", "settlement.acquiring" ->
                receipt(in, type.equals("settlement.transferred") ? "transfer" : "acquiring",
                        amount, text(body,"operationRef"), text(body,"partnerId"));
            case "payment.refunded", "payment.chargeback" -> {
                if (!"succeeded".equals(in.status()) && !"partially_refunded".equals(in.status())) {
                    throw invalidState("Only a succeeded payment can be refunded");
                }
                int remaining = in.amount() - in.refunded();
                if (amount == null) throw invalidState("Missing refund amount");
                int refund = amount;
                if (refund < 1 || refund > remaining) {
                    throw invalidState("Refund exceeds the charged amount");
                }
                int refunded = in.refunded() + refund;
                String status = refunded == in.amount() ? "refunded" : "partially_refunded";
                jdbc.sql("UPDATE payment_intent SET refunded_tenge = :r, status = :st, updated_at = current_timestamp WHERE id = :id")
                        .param("r", refunded).param("st", status).param("id", in.id()).update();
                reverseSettlement(in, refund);
            }
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown webhook event type");
        }
        event(in.id(), type, rawBody, eventId);
        return viewById(in.id());
    }

    // Normalized callbacks describe an already confirmed transfer allocation or final acquiring
    // cost. They cannot trigger a payout. The intent row is locked by applyWebhook.
    private void receipt(IntentRow in, String kind, Integer amount, String reference, String partner) {
        if (reference == null || reference.isBlank() || reference.length() > 128 || amount == null
                || !recipient(in).toString().equals(partner)) {
            throw invalidState("Receipt requires an operation reference, matching recipient and amount");
        }
        var prior = jdbc.sql("""
                SELECT intent_id=:id AND amount_tenge=:amount FROM payment_receipt
                WHERE provider=:provider AND kind=:kind AND operation_ref=:ref
                """).param("id",in.id()).param("amount",amount).param("provider",in.provider())
                .param("kind",kind).param("ref",reference).query(Boolean.class).optional();
        if (prior.isPresent()) {
            if (!prior.get()) throw invalidState("Inconsistent provider receipt");
            return;
        }
        int original = jdbc.sql("""
                SELECT amount_tenge FROM payment_settlement WHERE intent_id=:id AND kind='partner_payable'
                """).param("id",in.id()).query(Integer.class).optional()
                .orElseThrow(() -> invalidState("Receipt before capture"));
        if (kind.equals("transfer")) {
            long transferred = jdbc.sql("""
                    SELECT coalesce(sum(amount_tenge),0) FROM payment_receipt WHERE intent_id=:id AND kind='transfer'
                    """).param("id",in.id()).query(Long.class).single();
            // A late notification may arrive after a refund. Preserve that debt explicitly.
            if (amount <= 0 || amount > original - transferred) throw invalidState("Transfer exceeds capture");
        }
        int inserted = jdbc.sql("""
                INSERT INTO payment_receipt(provider,operation_ref,intent_id,kind,amount_tenge)
                VALUES (:provider,:ref,:id,:kind,:amount) ON CONFLICT DO NOTHING
                """).param("provider",in.provider()).param("ref",reference).param("id",in.id())
                .param("kind",kind).param("amount",amount).update();
        if (inserted != 1) throw invalidState("Conflicting receipt");
    }

    private static int money(tools.jackson.databind.JsonNode node) {
        if (!node.isIntegralNumber() || !node.canConvertToInt() || node.asInt() < 0)
            throw invalidState("Expected nonnegative integer KZT");
        return node.asInt();
    }

    private static String text(tools.jackson.databind.JsonNode body, String field) {
        return body.hasNonNull(field) && body.get(field).isString() ? body.get(field).asString() : null;
    }

    private static void requireAmount(IntentRow in, Integer amount) {
        if (amount != null && amount != in.amount()) {
            throw invalidState("Webhook amount does not match the intent");
        }
    }
}
