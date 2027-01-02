package com.zangar.beauty.promo.application;

import com.zangar.beauty.promo.domain.PromoCalculator;
import com.zangar.beauty.promo.domain.PromoEligibility;
import com.zangar.beauty.promo.domain.PromoQuote;
import com.zangar.beauty.promo.domain.PromoRejection;
import com.zangar.beauty.promo.infrastructure.PromoCodeRepository;
import com.zangar.beauty.promo.infrastructure.PromoRedemptionRepository;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Applying salon promo codes to appointments: quote, concurrency-safe reservation and the money register, with the
 * semantics of the Home Services engine. Amounts are server-derived integer tenge; a client only ever sends a code.
 * Lock order: the appointment row, then the promo row.
 */
@Service
public class PromoService {
    private static final Set<String> CLOSED = Set.of("cancelled", "declined", "no_show");

    private final PromoCodeRepository codes;
    private final PromoRedemptionRepository redemptions;
    private final Clock clock;

    PromoService(PromoCodeRepository codes, PromoRedemptionRepository redemptions, Clock clock) {
        this.codes = codes;
        this.redemptions = redemptions;
        this.clock = clock;
    }

    /** Preview for a new booking. A "from" price is only a starting point, so the result is indicative. */
    @Transactional(readOnly = true)
    public PromoQuote quote(String consumer, String rawCode, List<UUID> serviceIds) {
        var offer = redemptions.offer(serviceIds)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        PromoEligibility.Promo promo = find(offer.partnerId(), PromoEligibility.normalizeCode(rawCode), false);
        return evaluate(promo, consumer, offer.partnerId(), offer.amountTenge(), null, !offer.fixed());
    }

    /** Applies the code to the client's own appointment; idempotent for the same code. */
    @Transactional
    public PromoQuote apply(String consumer, UUID appointmentId, String rawCode) {
        var visit = ownVisit(consumer, appointmentId);
        requireOpen(visit);
        String code = PromoEligibility.normalizeCode(rawCode);
        var live = redemptions.live(appointmentId);
        if (live.isPresent()) {
            if (live.get().code().equals(code)) return live.get();
            throw new ApiException(HttpStatus.CONFLICT, "promo_already_applied", "Another promo code is already applied");
        }
        if (!"fixed".equals(visit.priceType())) {
            throw new PromoRejection("price_not_fixed", "A promo applies once the price is agreed");
        }
        PromoEligibility.Promo promo = find(visit.partnerId(), code, true); // serialises limit and budget checks
        PromoQuote quote = evaluate(promo, consumer, visit.partnerId(), visit.amountTenge(), appointmentId, false);
        redemptions.reserve(UUID.randomUUID(), promo.id(), appointmentId, consumer, quote);
        redemptions.repricePayment(appointmentId);
        return quote;
    }

    /** The client removes the code before paying. Repeating it changes nothing. */
    @Transactional
    public void remove(String consumer, UUID appointmentId) {
        var visit = ownVisit(consumer, appointmentId);
        requirePaymentOpen(visit);
        releaseReservation(appointmentId);
    }

    /** reserved -> released when the appointment is cancelled, declined or missed. Joins the caller's transaction. */
    @Transactional
    public void releaseReservation(UUID appointmentId) {
        redemptions.lockVisit(appointmentId);
        settle(appointmentId, "reserved", "release", "released");
    }

    /** Releases a batch (expiry), taking the code locks in one order first. */
    @Transactional
    public void releaseReservations(java.util.List<UUID> appointmentIds) {
        if (appointmentIds.isEmpty()) return;
        redemptions.lockCodesOf(appointmentIds);
        appointmentIds.forEach(this::releaseReservation);
    }

    /** reserved -> redeemed when the salon confirms the payment. Joins the caller's transaction. */
    @Transactional
    public void redeem(UUID appointmentId) {
        settle(appointmentId, "reserved", "redeem", "redeemed");
    }

    /**
     * redeemed -> reversed: the spend returns to the budget. Nothing calls it yet, because a confirmed Beauty payment is
     * final; it is here for the day payments can be returned.
     */
    @Transactional
    public void reverse(UUID appointmentId) {
        redemptions.lockVisit(appointmentId);
        settle(appointmentId, "redeemed", "reverse", "reversed");
    }

    private void settle(UUID appointmentId, String from, String kind, String to) {
        var row = redemptions.lockRedemption(appointmentId, from);
        if (row.isEmpty()) return;
        redemptions.settle(row.get(), kind, to);
        if (!"redeem".equals(kind)) redemptions.repricePayment(appointmentId);
    }

    /** A foreign appointment looks exactly like a missing one. */
    private PromoRedemptionRepository.Visit ownVisit(String consumer, UUID appointmentId) {
        return redemptions.lockVisit(appointmentId).filter(v -> v.consumer().equals(consumer))
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }

    private static void requireOpen(PromoRedemptionRepository.Visit visit) {
        if (CLOSED.contains(visit.status())) {
            throw new PromoRejection("order_closed", "The appointment is closed");
        }
        requirePaymentOpen(visit);
    }

    /** A claimed or confirmed amount is what one side already stated as paid. */
    private static void requirePaymentOpen(PromoRedemptionRepository.Visit visit) {
        if ("succeeded".equals(visit.paymentStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_order_paid", "The appointment is already paid");
        }
        if ("processing".equals(visit.paymentStatus())) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_payment_pending", "A payment is waiting for the salon");
        }
    }

    private PromoEligibility.Promo find(UUID partnerId, String code, boolean lock) {
        return codes.byCode(partnerId, code, lock).orElseThrow(() -> new PromoRejection("not_found", "Promo code not found"));
    }

    private PromoQuote evaluate(PromoEligibility.Promo p, String consumer, UUID partnerId, long amount, UUID excluded,
                                boolean indicative) {
        PromoCalculator.Discount d = PromoEligibility.evaluate(p, partnerId, amount, OffsetDateTime.now(clock),
                () -> redemptions.otherLiveVisits(consumer, excluded), () -> redemptions.liveUses(p.id()),
                () -> redemptions.liveUses(p.id(), consumer));
        return new PromoQuote(p.code(), p.kind(), amount, d.discountTenge(), d.platformFundedTenge(),
                d.businessFundedTenge(), d.payableTenge(), p.funding(), indicative);
    }

    /** What is due changed; a payment not yet claimed follows it. */
    @Transactional
    public void reprice(UUID appointmentId) {
        redemptions.repricePayment(appointmentId);
    }
}
