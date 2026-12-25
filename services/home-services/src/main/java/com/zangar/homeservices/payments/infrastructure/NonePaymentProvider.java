package com.zangar.homeservices.payments.infrastructure;

import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.web.ApiException;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/** Default when no real provider is configured: every payment operation is honestly unavailable. */
@Service
@ConditionalOnProperty(name = "zangar.payments.provider", havingValue = "none", matchIfMissing = true)
public class NonePaymentProvider implements PaymentProvider {

    public static ApiException unavailable() {
        return new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "payment_unavailable", "Payments are not configured");
    }

    @Override
    public String id() {
        return "none";
    }

    @Override
    public Outcome create(IntentDraft draft) {
        throw unavailable();
    }

    @Override
    public Outcome confirm(ConfirmRequest request) {
        throw unavailable();
    }

    @Override
    public Outcome cancel(IntentDraft draft) {
        throw unavailable();
    }

    @Override
    public Outcome refund(IntentDraft draft, int amountTenge) {
        throw unavailable();
    }
}
