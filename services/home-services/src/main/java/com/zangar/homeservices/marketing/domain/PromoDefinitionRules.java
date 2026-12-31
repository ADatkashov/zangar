package com.zangar.homeservices.marketing.domain;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.Objects;
import org.springframework.http.HttpStatus;

/**
 * Rules for defining and editing a promo code. Once any redemption exists the discount definition (kind, value, audience
 * rule, minimum order, start, service, stacking) is frozen so a customer's price never changes under an order; limits,
 * budget, cap and end date stay editable but may not go below what is already used.
 */
public final class PromoDefinitionRules {
    private PromoDefinitionRules() {}

    /** The stored definition and usage an edit is checked against. */
    public record Current(String kind, long value, String audience, String service, long minOrder, OffsetDateTime starts,
                          boolean stackable, long reserved, long spent, boolean active, long used, long redemptions) {}

    /** The stored value of a funding source; accepts the public names BUSINESS, ZANGAR and SHARED too. */
    public static String fundingCode(String funding, boolean hasPartner) {
        if (funding == null) return hasPartner ? "partner" : "platform";
        return switch (funding) {
            case "BUSINESS" -> "partner";
            case "ZANGAR" -> "platform";
            case "SHARED" -> "shared";
            default -> funding;
        };
    }

    /** The public name of a stored funding source. */
    public static String fundingSource(String code) {
        return switch (code) {
            case "partner" -> "BUSINESS";
            case "platform" -> "ZANGAR";
            default -> "SHARED";
        };
    }

    /** Platform share of the discount in basis points for a funding source. */
    public static int platformShareBps(String funding, Integer requestedShareBps) {
        return switch (funding) {
            case "platform" -> 10_000;
            case "partner" -> 0;
            case "shared" -> requestedShareBps == null ? 5_000 : requestedShareBps;
            default -> throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_funding", "Unknown funding source");
        };
    }

    public static void requirePeriod(OffsetDateTime startsAt, OffsetDateTime endsAt) {
        if (startsAt == null || endsAt == null || !endsAt.isAfter(startsAt)) {
            throw unprocessable("invalid_period", "The promo period is invalid");
        }
    }

    public static void requireEditable(Current cur, String kind, long value, String audience, String service, long minOrder,
                                       OffsetDateTime startsAt, OffsetDateTime endsAt, boolean stackable, Integer totalLimit,
                                       Long budgetTenge) {
        if (!cur.active()) {
            throw new ApiException(HttpStatus.CONFLICT, "promo_inactive", "A deactivated promo code cannot be edited; activate it first");
        }
        requirePeriod(startsAt, endsAt);
        if ("percent".equals(kind) && (value < 1 || value > 100)) {
            throw unprocessable("invalid_promo", "A percent promo must be 1 to 100");
        }
        if (cur.redemptions() > 0) {
            boolean same = cur.kind().equals(kind) && cur.value() == value && cur.audience().equals(audience)
                    && Objects.equals(cur.service(), service) && cur.minOrder() == minOrder && cur.starts().toInstant().equals(startsAt.toInstant())
                    && cur.stackable() == stackable;
            if (!same) {
                throw new ApiException(HttpStatus.CONFLICT, "promo_locked", "The discount definition is frozen once the code has been used");
            }
        }
        if (totalLimit != null && totalLimit < cur.used()) {
            throw unprocessable("limit_below_usage", "The total limit is below the redemptions already made (" + cur.used() + ")");
        }
        if (budgetTenge != null && budgetTenge < cur.reserved() + cur.spent()) {
            throw unprocessable("budget_below_usage", "The budget is below the amount already reserved or spent");
        }
    }

    public static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }
}
