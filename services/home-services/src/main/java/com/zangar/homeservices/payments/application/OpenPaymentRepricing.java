package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.OrderDiscountChanging;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.domain.PaymentProvider;
import com.zangar.homeservices.payments.infrastructure.PaymentEventRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.web.ApiException;
import org.springframework.context.event.EventListener;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/**
 * A payment keeps the amount it was opened with. When the discount changes, a payment nobody acted on yet is cancelled
 * (the next one takes the new amount); once the customer reported it paid, or the provider is processing it, the
 * discount is fixed. Runs in the caller's transaction, under the order lock.
 */
@Component
class OpenPaymentRepricing {
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository events;
    private final PaymentProvider provider;

    OpenPaymentRepricing(PaymentIntentRepository intents, PaymentEventRepository events, PaymentProvider provider) {
        this.intents = intents;
        this.events = events;
        this.provider = provider;
    }

    @EventListener
    void onDiscountChanging(OrderDiscountChanging event) {
        var active = intents.active(event.orderId());
        if (active.isEmpty()) return;
        IntentRow in = intents.lockById(active.get().id()).orElseThrow();
        if ("processing".equals(in.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "payment_in_progress", "The discount is fixed while a payment is being checked");
        }
        if (!"created".equals(in.status())) return;
        if (PaymentModes.DIRECT.equals(in.mode())) {
            intents.markCancelled(in.id());
            events.directEvent(in.id(), "payment.cancelled", "system", "system", in.amount(), null, "discount_changed");
        } else {
            intents.updateStatus(in.id(), provider.cancel(in.draft()).status());
            events.event(in.id(), "payment.cancelled", "{\"reason\":\"discount_changed\"}");
        }
    }
}
