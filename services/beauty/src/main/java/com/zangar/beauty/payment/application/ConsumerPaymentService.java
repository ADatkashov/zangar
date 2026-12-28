package com.zangar.beauty.payment.application;

import com.zangar.beauty.payment.domain.PaymentContext;
import com.zangar.beauty.payment.domain.PaymentRules;
import com.zangar.beauty.payment.domain.PaymentView;
import com.zangar.beauty.payment.infrastructure.PaymentRepository;
import com.zangar.beauty.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The consumer chooses how to pay and states that they paid. Neither marks the visit as paid. */
@Service
public class ConsumerPaymentService {
    private final PaymentRepository payments;

    ConsumerPaymentService(PaymentRepository payments) {
        this.payments = payments;
    }

    @Transactional(readOnly = true)
    public PaymentView payment(String consumer, UUID appointmentId) {
        return payments.view(context(consumer, appointmentId, false));
    }

    @Transactional
    public PaymentView chooseMethod(String consumer, UUID appointmentId, String method) {
        String chosen = PaymentRules.checkedMethod(method);
        PaymentContext context = context(consumer, appointmentId, true);
        PaymentView current = payments.view(context);
        if (chosen.equals(current.method())) return current;
        PaymentRules.requireVisit(context.appointmentStatus());
        if (PaymentRules.NOT_SELECTED.equals(current.status())) {
            payments.insert(appointmentId, chosen, context.amountTenge());
        } else if (PaymentRules.methodChangeable(current.status())) {
            payments.changeMethod(appointmentId, chosen);
        } else {
            throw PaymentRules.invalidState();
        }
        payments.addEvent(appointmentId, "consumer", consumer, "method_selected", null);
        return payments.view(context);
    }

    @Transactional
    public PaymentView claim(String consumer, UUID appointmentId) {
        PaymentContext context = context(consumer, appointmentId, true);
        PaymentView current = payments.view(context);
        if (PaymentRules.PROCESSING.equals(current.status()) || PaymentRules.SUCCEEDED.equals(current.status())) return current;
        PaymentRules.requireVisitDone(context.appointmentStatus());
        if (PaymentRules.NOT_SELECTED.equals(current.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "payment_method_required", "Choose a payment method first");
        }
        payments.claim(appointmentId);
        payments.addEvent(appointmentId, "consumer", consumer, "claimed", null);
        return payments.view(context);
    }

    private PaymentContext context(String consumer, UUID appointmentId, boolean lock) {
        return payments.forConsumer(consumer, appointmentId, lock).orElseThrow(PaymentErrors::appointmentNotFound);
    }
}
