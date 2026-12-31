package com.zangar.beauty.payment.application;

import com.zangar.beauty.appointment.infrastructure.AppointmentWriteRepository;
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
    private final AppointmentWriteRepository events;

    PartnerPaymentService(PaymentRepository payments, PromoService promos, AppointmentWriteRepository events) {
        this.events = events;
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

    /** The salon names the final amount of a "from" price; it is due only once the client accepts it. */
    @Transactional
    public PaymentView proposeFinalPrice(UUID partnerId, String subject, UUID appointmentId, int amountTenge) {
        PaymentContext context = context(partnerId, appointmentId, true);
        if (!"from".equals(context.priceType())) {
            throw new ApiException(HttpStatus.CONFLICT, "price_fixed", "The price of this visit is fixed");
        }
        if (amountTenge < context.priceFromTenge()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "final_price_too_low",
                    "The final amount cannot be lower than the booked price");
        }
        PaymentView current = payments.view(context);
        boolean same = context.finalPriceTenge() != null && context.finalPriceTenge() == amountTenge
                && !"declined".equals(context.finalPriceStatus());
        if (same) return current;
        PaymentRules.requireFinalPriceOpen(context.appointmentStatus(), current.status());
        payments.setFinalPrice(appointmentId, amountTenge, "proposed");
        promos.reprice(appointmentId);
        events.addEvent(appointmentId, "business", subject, "price_propose",
                context.appointmentStatus(), context.appointmentStatus(), null);
        return payments.view(context(partnerId, appointmentId, false));
    }

    private PaymentContext context(UUID partnerId, UUID appointmentId, boolean lock) {
        return payments.forPartner(partnerId, appointmentId, lock).orElseThrow(PaymentErrors::appointmentNotFound);
    }
}
