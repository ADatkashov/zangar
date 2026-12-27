package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.domain.PaymentProvider;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Service;

/**
 * Deterministic DEV/TEST payment simulation. Never active in the prod profile: with
 * {@code zangar.payments.provider=mock} and profile {@code prod} no bean is created and startup fails
 * closed instead of faking charges. Scenarios: {@code declined} (or last4 {@code 0002}), {@code pending},
 * {@code timeout}; anything else succeeds.
 */
@Service
@Profile("!prod")
@ConditionalOnProperty(name = "zangar.payments.provider", havingValue = "mock")
public class MockPaymentProvider implements PaymentProvider {

    @Override
    public String id() {
        return "mock";
    }

    @Override
    public Outcome create(IntentDraft draft) {
        return new Outcome("created", "mock_" + draft.intentId(), null);
    }

    @Override
    public Outcome confirm(ConfirmRequest request) {
        String ref = "mock_" + request.intent().intentId();
        if ("declined".equals(request.scenario()) || "0002".equals(request.last4())) {
            return new Outcome("failed", ref, "declined");
        }
        if ("pending".equals(request.scenario())) {
            return new Outcome("processing", ref, "pending");
        }
        if ("timeout".equals(request.scenario())) {
            return new Outcome("processing", ref, "timeout");
        }
        return new Outcome("succeeded", ref, null);
    }

    @Override
    public Outcome cancel(IntentDraft draft) {
        return new Outcome("cancelled", "mock_" + draft.intentId(), null);
    }

    @Override
    public Outcome refund(IntentDraft draft, int amountTenge) {
        return new Outcome("refunded", "mock_" + draft.intentId(), null);
    }
}
