package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.PaymentLifecycle;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.domain.PaymentWebhookSignature;
import com.zangar.homeservices.payments.infrastructure.PaymentEventRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.Optional;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.ApplicationEventPublisher;
import com.zangar.homeservices.payments.domain.OrderRefunded;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/** Signed provider callbacks: verified, replay-safe and applied under the intent lock. */
@Service
public class PaymentWebhookService {
    private final PaymentProvider provider;
    private final SettlementLedger ledger;
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository events;
    private final String webhookSecret;
    private final tools.jackson.databind.ObjectMapper json;
    private final ApplicationEventPublisher published;

    public PaymentWebhookService(PaymentProvider provider,
            SettlementLedger ledger, PaymentIntentRepository intents, PaymentEventRepository events,
                    @Value("${zangar.payments.webhook-secret:}") String webhookSecret,
                    tools.jackson.databind.ObjectMapper json, ApplicationEventPublisher published) {
        this.published = published;
        this.provider = provider;
        this.ledger = ledger;
        this.intents = intents;
        this.events = events;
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
        IntentRow in = intents.lockByProviderRef(providerId, providerRef)
                .orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        var seen = events.repeatsProviderEvent(eventId, in.id(), type, rawBody);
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
        events.event(in.id(), type, rawBody, eventId);
        return intents.viewById(in.id());
    }

    private void applyEvent(IntentRow in, String type, Integer amount, tools.jackson.databind.JsonNode body) {
        switch (type) {
            case "payment.succeeded" -> {
                if (PaymentLifecycle.succeeds(in, amount)) {
                    intents.markSucceeded(in.id());
                    ledger.recordSettlement(in);
                }
            }
            case "payment.failed" -> {
                if (PaymentLifecycle.fails(in, amount)) intents.markFailed(in.id());
            }
            case "payment.cancelled" -> {
                if (PaymentLifecycle.cancels(in, amount)) intents.markCancelled(in.id());
            }
            case "payment.processing" -> {
                if (PaymentLifecycle.startsProcessing(in, amount)) intents.markProcessing(in.id());
            }
            case "settlement.transferred", "settlement.acquiring" ->
                ledger.receipt(in, type.equals("settlement.transferred") ? "transfer" : "acquiring",
                        amount, text(body,"operationRef"), text(body,"partnerId"));
            case "payment.refunded", "payment.chargeback" -> refunded(in, amount);
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Unknown webhook event type");
        }
    }

    private void refunded(IntentRow in, Integer amount) {
        PaymentLifecycle.requireRefundable(in);
        if (amount == null) throw invalidState("Missing refund amount");
        int refund = PaymentLifecycle.refundAmount(in, Optional.of(amount));
        int refunded = in.refunded() + refund;
        intents.recordRefunded(in.id(), refunded, PaymentLifecycle.statusAfterRefund(refunded, in.amount()));
        ledger.reverseSettlement(in, refund);
        if (refunded == in.amount()) published.publishEvent(new OrderRefunded(in.orderId()));
    }

    private static int money(tools.jackson.databind.JsonNode node) {
        if (!node.isIntegralNumber() || !node.canConvertToInt() || node.asInt() < 0)
            throw invalidState("Expected nonnegative integer KZT");
        return node.asInt();
    }

    private static String text(tools.jackson.databind.JsonNode body, String field) {
        return body.hasNonNull(field) && body.get(field).isString() ? body.get(field).asString() : null;
    }
}
