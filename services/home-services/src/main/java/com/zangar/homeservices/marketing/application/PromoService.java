package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.dao.DuplicateKeyException;
import com.zangar.homeservices.marketing.domain.MarketingFeatures;
import com.zangar.homeservices.payments.domain.OrderDiscountChanging;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import com.zangar.homeservices.marketing.application.PromoModels.Quote;
import com.zangar.homeservices.marketing.domain.PromoCalculator;
import com.zangar.homeservices.marketing.domain.PromoEligibility;
import com.zangar.homeservices.marketing.domain.PromoRejection;
import com.zangar.homeservices.marketing.infrastructure.PromoRedemptionRepository;

/**
 * Applying promo codes: quote, concurrency-safe reservation and the money register.
 * All amounts are server-derived integer tenge; the client only ever sends a code (never a price or a discount).
 * A reservation locks the promo row, so limits and the budget cannot be exceeded by concurrent requests.
 */
@Service
public class PromoService {
    record Order(UUID id, UUID partnerId, String consumer, String status, long amountTenge) {}

    private final PromoRedemptionRepository repository;

    private final MarketingFlags flags;
    private final ApplicationEventPublisher events;

    PromoService(PromoRedemptionRepository repository, MarketingFlags flags, ApplicationEventPublisher events) {
        this.repository = repository;
        this.flags = flags;
        this.events = events;
    }

    /** Quote for a service offer at checkout (before the order exists). The amount is the offer's fixed price snapshot. */
    @Transactional(readOnly = true)
    public Quote quoteForOffer(String consumer, String rawCode, UUID offerId) {
        var offer = repository.findOffer(offerId).orElseThrow(PromoService::serviceNotFound);
        if (!offer.active()) {
            throw serviceNotFound();
        }
        boolean fixed = "fixed".equals(offer.priceType());
        if (!fixed && !"from".equals(offer.priceType())) {
            throw new PromoRejection("price_not_fixed", "A promo applies once the price is agreed");
        }
        PromoEligibility.Promo p = find(PromoEligibility.normalizeCode(rawCode), false);
        Quote q = evaluate(p, consumer, offer.partnerId(), offer.priceFrom(), null);
        // A "from" price is only a starting point: the discount is indicative until the final price is agreed.
        return fixed ? q : new Quote(q.code(), q.kind(), q.orderAmountTenge(), q.discountTenge(), q.platformFundedTenge(),
                q.partnerFundedTenge(), q.payableTenge(), q.funding(), true);
    }

    /** Applies the code to an order: server-derived amount, locked promo row, idempotent per order. */
    @Transactional
    public Quote reserve(String consumer, UUID orderId, String rawCode, String idempotencyKey) {
        Order order = loadOrder(orderId, true);
        if (!order.consumer().equals(consumer)) {
            throw orderNotFound();
        }
        if (List.of("cancelled", "declined").contains(order.status())) {
            throw new PromoRejection("order_closed", "The order is closed");
        }
        if (repository.orderPaid(orderId)) {
            throw new PromoRejection("order_paid", "The order is already paid");
        }
        String code = PromoEligibility.normalizeCode(rawCode);
        var live = repository.liveRedemption(orderId);
        if (live.isPresent()) {
            // Idempotent replay of the same code returns the existing result; another code needs a release first.
            if (live.get().code().equals(code)) {
                var r = live.get();
                return new Quote(code, r.kind(), r.orderAmountTenge(), r.discountTenge(), r.platformFundedTenge(),
                        r.partnerFundedTenge(), r.orderAmountTenge() - r.discountTenge(), r.funding(), false);
            }
            throw new ApiException(HttpStatus.CONFLICT, "promo_already_applied", "Another promo is already applied to this order");
        }
        PromoEligibility.Promo p = find(code, true); // FOR UPDATE: serialises limit/budget checks for this promo
        Quote q = evaluate(p, consumer, order.partnerId(), order.amountTenge(), orderId);
        events.publishEvent(new OrderDiscountChanging(orderId));
        // An online confirmation takes no order lock: it may have committed while the open payment was being cancelled.
        if (repository.orderPaid(orderId)) {
            throw new PromoRejection("order_paid", "The order is already paid");
        }
        UUID id = UUID.randomUUID();
        try {
            repository.insertReservation(id, p.id(), orderId, consumer, q, idempotencyKey, p.maxDiscount());
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_already_applied", "A promo is already applied to this order");
        }
        repository.addReserved(p.id(), q.discountTenge());
        repository.ledger(p.id(), id, "reserve", q.platformFundedTenge(), q.partnerFundedTenge());
        return q;
    }

    /** The customer removes the code before payment. */
    @Transactional
    public void release(String consumer, UUID orderId) {
        Order order = loadOrder(orderId, true);
        if (!order.consumer().equals(consumer)) {
            throw orderNotFound();
        }
        if (repository.orderPaid(orderId) || repository.liveRedemption(orderId).isEmpty()) {
            return;
        }
        events.publishEvent(new OrderDiscountChanging(orderId));
        releaseOrder(orderId);
    }

    /** reserved -> released (order cancelled/declined or code removed). No-op without a reservation. */
    @Transactional
    public void releaseOrder(UUID orderId) {
        settle(orderId, "reserved", "released", "release");
    }

    /** reserved -> redeemed: the order was paid with the discount applied. */
    @Transactional
    public void redeemOrder(UUID orderId) {
        settle(orderId, "reserved", "redeemed", "redeem");
    }

    /**
     * redeemed -> reversed: everything paid was refunded. History is kept, spend is returned. A partial refund changes
     * nothing: the customer got back money actually paid and the discount stays spent.
     */
    @Transactional
    public void reverseOrder(UUID orderId) {
        settle(orderId, "redeemed", "reversed", "reverse");
    }

    /**
     * The agreed value of an order with a reserved code changed. The discount is recomputed from the terms taken when it
     * was applied: a percent follows the new value, a fixed sum stays, the cap holds, and growth is limited to what is
     * left of the budget. If the code no longer gives anything (below its minimum) the reservation is released.
     */
    @Transactional
    public void reprice(UUID orderId) {
        repository.findOrder(orderId, true);
        var row = repository.lockRedemption(orderId, "reserved");
        if (row.isEmpty()) {
            return;
        }
        var r = row.get();
        repository.lockPromo(r.promoId());
        var p = repository.termsOf(r.promoId());
        long amount = loadOrder(orderId, false).amountTenge();
        PromoCalculator.Discount d;
        try {
            d = PromoCalculator.compute(new PromoCalculator.Rule(p.kind(), p.value(), p.minOrder(), r.maxDiscountTenge(), p.shareBps()), amount);
        } catch (PromoRejection gone) {
            releaseOrder(orderId);
            return;
        }
        long discount = d.discountTenge();
        if (p.budget() != null) {
            discount = Math.min(discount, r.discountTenge() + Math.max(0, p.budget() - p.reserved() - p.spent()));
        }
        long platform = Math.multiplyExact(discount, (long) p.shareBps()) / 10_000;
        repository.ledger(r.promoId(), r.id(), "release", r.platformFundedTenge(), r.partnerFundedTenge());
        repository.addReserved(r.promoId(), discount - r.discountTenge());
        repository.reprice(r.id(), amount, discount, platform);
        repository.ledger(r.promoId(), r.id(), "reserve", platform, discount - platform);
    }

    private void settle(UUID orderId, String from, String to, String kind) {
        var row = repository.lockRedemption(orderId, from);
        if (row.isEmpty()) {
            return;
        }
        var r = row.get();
        repository.lockPromo(r.promoId());
        repository.applyToPromoTotals(kind, r.promoId(), r.discountTenge());
        repository.setRedemptionStatus(r.id(), to);
        repository.ledger(r.promoId(), r.id(), kind, r.platformFundedTenge(), r.partnerFundedTenge());
    }

    Order loadOrder(UUID orderId, boolean lock) {
        var o = repository.findOrder(orderId, lock).orElseThrow(PromoService::orderNotFound);
        long amount = PromoEligibility.orderAmount(o.approvedEstimates(), o.approvedEstimatesTenge(), o.priceType(), o.priceFrom());
        return new Order(o.id(), o.partnerId(), o.consumer(), o.status(), amount);
    }

    private PromoEligibility.Promo find(String code, boolean lock) {
        return repository.findPromo(code, lock).orElseThrow(() -> new PromoRejection("not_found", "Promo code not found"));
    }

    /** {@code excludeOrder} is the order being priced (ignored by first/repeat checks). */
    private Quote evaluate(PromoEligibility.Promo p, String consumer, UUID orderPartner, long amount, UUID excludeOrder) {
        if (!"partner".equals(p.funding()) && !flags.enabled(MarketingFeatures.PLATFORM_FUNDING)) {
            throw new PromoRejection("funding_disabled", "This promo code cannot be used now");
        }
        PromoCalculator.Discount d = PromoEligibility.evaluate(p, consumer, orderPartner, amount,
                () -> repository.otherLiveOrders(consumer, excludeOrder), () -> repository.liveUses(p.id()),
                () -> repository.liveUses(p.id(), consumer));
        return new Quote(p.code(), p.kind(), amount, d.discountTenge(), d.platformFundedTenge(), d.partnerFundedTenge(),
                d.payableTenge(), p.funding(), false);
    }

    private static ApiException orderNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "order_not_found", "Order not found");
    }

    private static ApiException serviceNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
    }
}
