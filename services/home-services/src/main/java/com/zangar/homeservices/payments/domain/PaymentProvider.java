package com.zangar.homeservices.payments.domain;

import java.util.UUID;

/**
 * The payment provider seam: the only place a PSP talks to. Amounts and ownership are decided by the
 * service before this is called; the provider only executes money movement (or, for the mock, simulates
 * it deterministically in DEV/TEST). A real PSP replaces this interface without touching callers.
 */
public interface PaymentProvider {
    /** Everything a provider needs to create or act on an intent. Amounts are server-computed integer tenge. */
    record IntentDraft(UUID intentId, UUID orderId, String consumerSubject, int amountTenge, int commissionTenge) {}

    /** Confirm inputs: the chosen saved method's display data and (mock only) a deterministic scenario. */
    record ConfirmRequest(IntentDraft intent, String brand, String last4, String scenario) {}

    /** Normalized outcome: intent status, provider reference, and a stable machine code when relevant. */
    record Outcome(String status, String providerRef, String code) {}

    String id();

    Outcome create(IntentDraft draft);

    Outcome confirm(ConfirmRequest request);

    Outcome cancel(IntentDraft draft);

    Outcome refund(IntentDraft draft, int amountTenge);
}
