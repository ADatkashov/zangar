package com.zangar.beauty.payment.application;

import com.zangar.beauty.payment.domain.PaymentContext;
import com.zangar.beauty.payment.domain.PaymentRules;
import com.zangar.beauty.payment.domain.PaymentView;
import com.zangar.beauty.payment.infrastructure.PaymentRepository;
import com.zangar.beauty.promo.application.PromoService;
import com.zangar.beauty.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Only the salon that performed the visit confirms or rejects its payment. */
@Service
public class PartnerPaymentService {
    private final PaymentRepository payments;
    private final PromoService promos;

    PartnerPaymentService(PaymentRepository payments, PromoService promos) {
        this.promos = promos;
        this.payments = payments;
    }

    @Transactional(readOnly = true)
    public PaymentView payment(UUID partnerId, UUID appointmentId) {
        return payments.view(context(partnerId, appointmentId, false));
    }

    /** Also records money handed over without a claim; a repeated confirmation changes nothing. */
    @Transactional
    public PaymentView confirm(UUID partnerId, String subject, UUID appointmentId, int amountTenge, String method) {
        PaymentContext context = context(partnerId, appointmentId, true);
        if (context.consumer().equals(subject)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "self_confirmation", "Nobody confirms the payment of their own visit");
        }
        PaymentView current = payments.view(context);
        if (amountTenge != current.amountTenge()) {
            throw new ApiException(HttpStatus.CONFLICT, "amount_mismatch", "The amount differs from the price of the visit");
        }
        if (PaymentRules.SUCCEEDED.equals(current.status())) return current;
        PaymentRules.requireVisitDone(context.appointmentStatus());
        String paidBy = PaymentRules.checkedMethod(method != null ? method : current.method());
        if (PaymentRules.NOT_SELECTED.equals(current.status())) payments.insert(appointmentId, paidBy, context.amountTenge());
        payments.confirm(appointmentId, paidBy, subject);
        payments.addEvent(appointmentId, "business", subject, "confirmed", null);
        promos.redeem(appointmentId);
        return payments.view(context);
    }

    /** The salon did not receive a claimed payment: the record becomes disputed until claimed again or confirmed. */
    @Transactional
    public PaymentView reject(UUID partnerId, String subject, UUID appointmentId, String reason) {
        PaymentContext context = context(partnerId, appointmentId, true);
        PaymentView current = payments.view(context);
        if (PaymentRules.DISPUTED.equals(current.status())) return current;
        if (!PaymentRules.PROCESSING.equals(current.status())) throw PaymentRules.invalidState();
        payments.reject(appointmentId, reason.strip());
        payments.addEvent(appointmentId, "business", subject, "rejected", reason.strip());
        return payments.view(context);
    }

    private PaymentContext context(UUID partnerId, UUID appointmentId, boolean lock) {
        return payments.forPartner(partnerId, appointmentId, lock).orElseThrow(PaymentErrors::appointmentNotFound);
    }
}
