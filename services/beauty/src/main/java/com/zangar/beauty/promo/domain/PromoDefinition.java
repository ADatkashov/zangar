package com.zangar.beauty.promo.domain;

import com.zangar.beauty.web.ApiException;
import java.time.OffsetDateTime;
import java.util.Set;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;

/** A new promo code as a salon defines it, checked and normalised. */
public record PromoDefinition(String code, String kind, long value, String audienceRule, long minOrderTenge,
                              Long maxDiscountTenge, OffsetDateTime startsAt, OffsetDateTime endsAt, Integer totalLimit,
                              int perUserLimit, Long budgetTenge) {
    public static final String BUSINESS = "business";
    private static final Pattern CODE = Pattern.compile("[A-Z0-9][A-Z0-9_-]{2,31}");
    private static final Set<String> KINDS = Set.of("fixed", "percent");
    private static final Set<String> AUDIENCES = Set.of("any", "first_order", "repeat_order");
    private static final Set<String> FUNDING = Set.of(BUSINESS, "zangar", "shared");

    /**
     * Fills the defaults and refuses an impossible definition. {@code funding} may be omitted; ZANGAR and shared funding
     * exist in the model but are switched off.
     */
    public static PromoDefinition checked(String code, String kind, long value, String audienceRule, Long minOrderTenge,
                                          Long maxDiscountTenge, OffsetDateTime startsAt, OffsetDateTime endsAt,
                                          Integer totalLimit, Integer perUserLimit, Long budgetTenge, String funding,
                                          OffsetDateTime now) {
        requireFunding(funding == null ? BUSINESS : funding);
        String normalized = code == null ? "" : code.strip().toUpperCase(java.util.Locale.ROOT);
        String audience = audienceRule == null ? "any" : audienceRule;
        if (!CODE.matcher(normalized).matches()) {
            throw invalid("The code is 3 to 32 latin letters, digits, - or _");
        }
        if (!KINDS.contains(kind) || value < 1 || ("percent".equals(kind) && value > 100)) {
            throw invalid("A fixed discount is positive tenge; a percent one is 1 to 100");
        }
        if (!AUDIENCES.contains(audience)) {
            throw invalid("Unknown audience rule");
        }
        if (startsAt == null || endsAt == null || !endsAt.isAfter(startsAt) || !endsAt.isAfter(now)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The promo period is invalid");
        }
        int perUser = perUserLimit == null ? 1 : perUserLimit;
        long minimum = minOrderTenge == null ? 0 : minOrderTenge;
        if (perUser < 1 || minimum < 0 || notPositive(totalLimit) || notPositive(maxDiscountTenge) || notPositive(budgetTenge)) {
            throw invalid("Limits, cap and budget are positive numbers");
        }
        return new PromoDefinition(normalized, kind, value, audience, minimum, maxDiscountTenge, startsAt, endsAt,
                totalLimit, perUser, budgetTenge);
    }

    private static void requireFunding(String funding) {
        if (!FUNDING.contains(funding)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_funding", "Unknown funding source");
        }
        if (!BUSINESS.equals(funding)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "funding_unavailable",
                    "Only business funded promo codes are available");
        }
    }

    private static boolean notPositive(Number limit) {
        return limit != null && limit.longValue() < 1;
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_promo", message);
    }
}
