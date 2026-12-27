package com.zangar.homeservices.marketing.domain;

import java.time.OffsetDateTime;
import java.util.UUID;
import java.util.function.LongSupplier;

/** Every promo eligibility rule in one place. Pure: usage counts are supplied lazily by the caller, in rule order. */
public final class PromoEligibility {
    public static final String SERVICE_ID = "home-services";

    private PromoEligibility() {}

    /** A stored promo definition as far as eligibility and pricing need it. */
    public record Promo(UUID id, String code, String kind, long value, String audienceRule, String serviceCode,
                        UUID partnerId, String personalSubject, long minOrder, Long maxDiscount, OffsetDateTime startsAt,
                        OffsetDateTime endsAt, Integer totalLimit, int perUserLimit, Long budget, long reserved,
                        long spent, String funding, int shareBps, boolean active) {}

    /**
     * @param otherOrders the customer's live orders other than the one being priced
     * @param totalUses live redemptions of this promo
     * @param customerUses live redemptions of this promo by this customer
     */
    public static PromoCalculator.Discount evaluate(Promo p, String consumer, UUID orderPartner, long amount,
                                                    LongSupplier otherOrders, LongSupplier totalUses, LongSupplier customerUses) {
        OffsetDateTime now = OffsetDateTime.now();
        if (!p.active()) throw new PromoRejection("inactive", "This promo code is not active");
        if (now.isBefore(p.startsAt())) throw new PromoRejection("not_started", "This promo code is not valid yet");
        if (!now.isBefore(p.endsAt())) throw new PromoRejection("expired", "This promo code has expired");
        if (p.serviceCode() != null && !SERVICE_ID.equals(p.serviceCode())) throw new PromoRejection("wrong_service", "This promo code is for another service");
        if (p.partnerId() != null && !p.partnerId().equals(orderPartner)) throw new PromoRejection("wrong_partner", "This promo code is for another company");
        if (p.personalSubject() != null && !p.personalSubject().equals(consumer)) throw new PromoRejection("not_found", "Promo code not found");
        long others = otherOrders.getAsLong();
        if ("first_order".equals(p.audienceRule()) && others > 0) throw new PromoRejection("not_first_order", "This promo code is for a first order only");
        if ("repeat_order".equals(p.audienceRule()) && others == 0) throw new PromoRejection("not_repeat_order", "This promo code is for a repeat order only");
        if (p.totalLimit() != null) {
            long used = totalUses.getAsLong();
            if (used >= p.totalLimit()) throw new PromoRejection("limit_reached", "This promo code has been fully used");
        }
        long mine = customerUses.getAsLong();
        if (mine >= p.perUserLimit()) throw new PromoRejection("user_limit_reached", "You have already used this promo code");
        PromoCalculator.Discount d = PromoCalculator.compute(
                new PromoCalculator.Rule(p.kind(), p.value(), p.minOrder(), p.maxDiscount(), p.shareBps()), amount);
        if (p.budget() != null && p.reserved() + p.spent() + d.discountTenge() > p.budget()) {
            throw new PromoRejection("budget_exhausted", "The promo budget is exhausted");
        }
        return d;
    }

    /** Server-side order amount: approved estimates when present, else the fixed price snapshot (same rule as payments). */
    public static long orderAmount(long approvedEstimates, long approvedEstimatesTenge, String priceType, Integer priceFrom) {
        if (approvedEstimates > 0) {
            return approvedEstimatesTenge;
        } else if ("fixed".equals(priceType) && priceFrom != null) {
            return priceFrom.longValue();
        }
        throw new PromoRejection("price_not_fixed", "A promo applies once the price is agreed");
    }

    public static String normalizeCode(String code) {
        if (code == null) {
            throw new PromoRejection("not_found", "Promo code not found");
        }
        return code.strip().toUpperCase(java.util.Locale.ROOT);
    }
}
