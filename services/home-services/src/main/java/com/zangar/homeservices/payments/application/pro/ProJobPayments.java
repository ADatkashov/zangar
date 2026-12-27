package com.zangar.homeservices.payments.application.pro;

import com.zangar.homeservices.payments.application.DirectPaymentViews.OrderPayment;
import com.zangar.homeservices.payments.application.DirectPayments;
import com.zangar.homeservices.payments.application.OrderPaymentQueries;
import com.zangar.homeservices.payments.infrastructure.PaymentAccessRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Payment of a job for the specialist assigned to it. */
@Service
public class ProJobPayments {
    private final PaymentAccessRepository access;
    private final OrderPaymentQueries orderPayments;
    private final DirectPayments direct;

    public ProJobPayments(PaymentAccessRepository access, OrderPaymentQueries orderPayments, DirectPayments direct) {
        this.access = access;
        this.orderPayments = orderPayments;
        this.direct = direct;
    }

    public OrderPayment payment(String subject, UUID jobId) {
        return orderPayments.orderPayment(jobId, subject, access.assigned(subject, jobId).collector(), false);
    }

    @Transactional
    public OrderPayment confirm(String subject, UUID jobId, int amountTenge, String method) {
        if (!access.assigned(subject, jobId).collector()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "not_collector", "Your company has not allowed you to confirm payments");
        }
        direct.confirm(jobId, "specialist", subject, amountTenge, method);
        return orderPayments.orderPayment(jobId, subject, true, false);
    }
}
