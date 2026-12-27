package com.zangar.homeservices.payments.domain;

import java.util.UUID;

public record IntentRow(UUID id, UUID orderId, String consumer, String provider, String providerRef,
                             int amount, int commission, int refunded, String status, String currency, String idempotencyKey, Integer bps, UUID partner, String mode) {
    public PaymentProvider.IntentDraft draft() {
        return new PaymentProvider.IntentDraft(id, orderId, consumer, amount, commission);
    }
}
