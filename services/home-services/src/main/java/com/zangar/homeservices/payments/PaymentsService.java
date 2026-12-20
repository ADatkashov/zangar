package com.zangar.homeservices.payments;

import static com.zangar.homeservices.payments.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.PaymentErrors.notFound;

import com.zangar.homeservices.web.ApiException;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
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

    public record IntentView(UUID id, UUID orderId, String orderNumber, String status, int amountTenge,
                             int commissionTenge, int refundedTenge, String provider, String currency, String createdAt) {}

    public record MethodView(UUID id, String provider, String brand, String last4, boolean isDefault) {}

    public record Created(IntentView view, boolean created) {}

    private record MethodRow(UUID id, String brand, String last4) {}

    private record OrderAmount(String status, String priceType, Integer priceFrom, int approvedTotal, int approvedCount, boolean confirmed) {}

    private static final Set<String> SCENARIOS = Set.of("declined", "pending", "timeout");

    private static final String VIEW_SELECT = """
            SELECT pi.id, pi.order_id, b.order_number, pi.status, pi.amount_tenge, 0 AS commission_tenge,
                   pi.refunded_tenge, pi.provider, pi.currency, pi.created_at
            FROM payment_intent pi JOIN booking_request b ON b.id = pi.order_id
            """;

    private final JdbcClient jdbc;
    private final PaymentProvider provider;
    private final int commissionBps;
    private final String webhookSecret;
    private final tools.jackson.databind.ObjectMapper json;
    private final SettlementLedger ledger;

    PaymentsService(JdbcClient jdbc, PaymentProvider provider,
                    @Value("${zangar.payments.commission-bps:0}") int commissionBps,
                    @Value("${zangar.payments.webhook-secret:}") String webhookSecret,
                    tools.jackson.databind.ObjectMapper json,
                    SettlementLedger ledger) {
        if (commissionBps < 0 || commissionBps > 10_000) {
            throw new IllegalStateException("zangar.payments.commission-bps must be between 0 and 10000");
        }
        this.jdbc = jdbc;
        this.provider = provider;
        this.commissionBps = commissionBps;
        this.webhookSecret = webhookSecret == null ? "" : webhookSecret;
        this.json = json;
        this.ledger = ledger;
    }

    private static IntentView view(ResultSet rs, int n) throws SQLException {
        OffsetDateTime created = rs.getObject("created_at", OffsetDateTime.class);
        return new IntentView(rs.getObject("id", UUID.class), rs.getObject("order_id", UUID.class), rs.getString("order_number"),
                rs.getString("status"), rs.getInt("amount_tenge"), rs.getInt("commission_tenge"), rs.getInt("refunded_tenge"),
                rs.getString("provider"), rs.getString("currency"), created == null ? null : created.toString());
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

    private Optional<IntentView> viewWhere(String where, String param, Object value) {
        return jdbc.sql(VIEW_SELECT + where).param(param, value).query(PaymentsService::view).optional();
    }

    private IntentView viewById(UUID id) {
        return viewWhere("WHERE pi.id = :v", "v", id)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
    }

    private Optional<IntentRow> ownedIntent(String consumer, UUID id) {
        return jdbc.sql(IntentRow.RAW_SELECT + "WHERE pi.id = :id AND pi.consumer_subject = :c FOR UPDATE")
                .param("id", id).param("c", consumer).query(IntentRow::raw).optional();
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
        if ("succeeded".equals(outcome.status())) ledger.recordSettlement(in);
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
        IntentRow in = jdbc.sql(IntentRow.RAW_SELECT + "WHERE pi.id = :id FOR UPDATE")
                .param("id", intentId).query(IntentRow::raw).optional()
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
        ledger.reverseSettlement(in, amount);
        return viewById(intentId);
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
        IntentRow in = jdbc.sql(IntentRow.RAW_SELECT + "WHERE pi.provider = :p AND pi.provider_ref = :r FOR UPDATE")
                .param("p", providerId).param("r", providerRef).query(IntentRow::raw).optional()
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
                    ledger.recordSettlement(in);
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
                ledger.receipt(in, type.equals("settlement.transferred") ? "transfer" : "acquiring",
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
                ledger.reverseSettlement(in, refund);
            }
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown webhook event type");
        }
        event(in.id(), type, rawBody, eventId);
        return viewById(in.id());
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
