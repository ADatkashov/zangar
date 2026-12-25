package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.domain.PaymentWebhookSignature;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.payments.infrastructure.SettlementLedger;
import com.zangar.homeservices.web.ApiException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

@Service
public class PaymentWebhookService {
    private final JdbcClient jdbc;
    private final PaymentProvider provider;
    private final SettlementLedger ledger;
    private final PaymentIntentRepository intents;
    private final String webhookSecret;
    private final tools.jackson.databind.ObjectMapper json;

    public PaymentWebhookService(JdbcClient jdbc, PaymentProvider provider,
            SettlementLedger ledger, PaymentIntentRepository intents,
                    @Value("${zangar.payments.webhook-secret:}") String webhookSecret,
                    tools.jackson.databind.ObjectMapper json) {
        this.jdbc = jdbc;
        this.provider = provider;
        this.ledger = ledger;
        this.intents = intents;
        this.webhookSecret = webhookSecret == null ? "" : webhookSecret;
        this.json = json;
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
            return intents.viewById(in.id());
        }
        Integer amount = body.hasNonNull("amountTenge") ? money(body.get("amountTenge")) : null;
        Integer commission = body.hasNonNull("commissionTenge") ? money(body.get("commissionTenge")) : null;
        if (commission != null && commission != in.commission()) {
            throw invalidState("Webhook commission does not match the intent");
        }
        applyEvent(in, type, amount, body);
        intents.event(in.id(), type, rawBody, eventId);
        return intents.viewById(in.id());
    }

    private void applyEvent(IntentRow in, String type, Integer amount, tools.jackson.databind.JsonNode body) {
        switch (type) {
            case "payment.succeeded" -> succeeded(in, amount);
            case "payment.failed" -> failed(in, amount);
            case "payment.cancelled" -> cancelled(in, amount);
            case "payment.processing" -> processing(in, amount);
            case "settlement.transferred", "settlement.acquiring" ->
                ledger.receipt(in, type.equals("settlement.transferred") ? "transfer" : "acquiring",
                        amount, text(body,"operationRef"), text(body,"partnerId"));
            case "payment.refunded", "payment.chargeback" -> refunded(in, amount);
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown webhook event type");
        }
    }

    private void succeeded(IntentRow in, Integer amount) {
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

    private void failed(IntentRow in, Integer amount) {
        requireAmount(in, amount);
        if ("created".equals(in.status()) || "processing".equals(in.status())) {
            jdbc.sql("UPDATE payment_intent SET status = 'failed', updated_at = current_timestamp WHERE id = :id")
                    .param("id", in.id()).update();
        } else if (!"failed".equals(in.status())) {
            throw invalidState("Payment cannot fail in its current state");
        }
    }

    private void cancelled(IntentRow in, Integer amount) {
        requireAmount(in, amount);
        if ("created".equals(in.status()) || "processing".equals(in.status())) {
            jdbc.sql("UPDATE payment_intent SET status = 'cancelled', updated_at = current_timestamp WHERE id = :id")
                    .param("id", in.id()).update();
        } else if (!"cancelled".equals(in.status())) {
            throw invalidState("Payment cannot be cancelled in its current state");
        }
    }

    private void processing(IntentRow in, Integer amount) {
        requireAmount(in, amount);
        if ("created".equals(in.status())) {
            jdbc.sql("UPDATE payment_intent SET status = 'processing', updated_at = current_timestamp WHERE id = :id")
                    .param("id", in.id()).update();
        } else if (!"processing".equals(in.status()) && !"succeeded".equals(in.status())) {
            throw invalidState("Payment cannot move to processing in its current state");
        }
    }

    private void refunded(IntentRow in, Integer amount) {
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
