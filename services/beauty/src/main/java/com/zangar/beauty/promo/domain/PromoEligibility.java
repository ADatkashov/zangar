package com.zangar.beauty.promo.domain;

import java.time.OffsetDateTime;
import java.util.Locale;
import java.util.UUID;
import java.util.function.LongSupplier;

/** Every eligibility rule in one place. Pure: usage counts are supplied lazily by the caller, in rule order. */
public final class PromoEligibility {
    private PromoEligibility() {}

    /** A stored promo as far as eligibility and pricing need it. */
    public record Promo(UUID id, UUID partnerId, String code, String kind, long value, String audienceRule, long minOrder,
                        Long maxDiscount, OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit,
                        int perUserLimit, Long budget, long reserved, long spent, String funding, int shareBps,
                        boolean active) {}

    /**
     * @param otherVisits the client's live appointments other than the one being priced
     * @param totalUses live redemptions of this promo
     * @param clientUses live redemptions of this promo by this client
     */
    public static PromoCalculator.Discount evaluate(Promo p, UUID visitPartner, long amount, OffsetDateTime now,
                                                    LongSupplier otherVisits, LongSupplier totalUses,
                                                    LongSupplier clientUses) {
        if (!p.active()) throw new PromoRejection("inactive", "This promo code is not active");
        if (now.isBefore(p.startsAt())) throw new PromoRejection("not_started", "This promo code is not valid yet");
        if (!now.isBefore(p.endsAt())) throw new PromoRejection("expired", "This promo code has expired");
        if (!p.partnerId().equals(visitPartner)) throw new PromoRejection("wrong_partner", "This promo code is for another salon");
        requireAudience(p.audienceRule(), otherVisits);
        if (p.totalLimit() != null && totalUses.getAsLong() >= p.totalLimit()) {
            throw new PromoRejection("limit_reached", "This promo code has been fully used");
        }
        if (clientUses.getAsLong() >= p.perUserLimit()) {
            throw new PromoRejection("user_limit_reached", "You have already used this promo code");
        }
        PromoCalculator.Discount d = PromoCalculator.compute(
                new PromoCalculator.Rule(p.kind(), p.value(), p.minOrder(), p.maxDiscount(), p.shareBps()), amount);
        if (p.budget() != null && p.reserved() + p.spent() + d.discountTenge() > p.budget()) {
            throw new PromoRejection("budget_exhausted", "The promo budget is exhausted");
        }
        return d;
    }

    private static void requireAudience(String rule, LongSupplier otherVisits) {
        if ("first_order".equals(rule) && otherVisits.getAsLong() > 0) {
            throw new PromoRejection("not_first_order", "This promo code is for a first visit only");
        }
        if ("repeat_order".equals(rule) && otherVisits.getAsLong() == 0) {
            throw new PromoRejection("not_repeat_order", "This promo code is for a repeat visit only");
        }
    }

    public static String normalizeCode(String code) {
        if (code == null || code.isBlank()) {
            throw new PromoRejection("not_found", "Promo code not found");
        }
        return code.strip().toUpperCase(Locale.ROOT);
    }
}
