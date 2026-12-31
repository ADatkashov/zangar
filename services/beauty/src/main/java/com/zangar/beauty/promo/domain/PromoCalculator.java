package com.zangar.beauty.promo.domain;

/**
 * The only place where a Beauty promo discount is computed, with the rounding of the Home Services engine: integer tenge,
 * percent discounts round down, the platform part of a split rounds down and the business keeps the remainder.
 */
public final class PromoCalculator {
    /** The client always pays at least this much; a discount never makes a visit free. */
    public static final long MIN_PAYABLE_TENGE = 1;

    private PromoCalculator() {}

    public record Rule(String kind, long value, long minOrderTenge, Long maxDiscountTenge, int platformShareBps) {}

    public record Discount(long discountTenge, long platformFundedTenge, long businessFundedTenge, long payableTenge) {}

    public static Discount compute(Rule rule, long amountTenge) {
        if (amountTenge <= 0) {
            throw new PromoRejection("invalid_amount", "The visit has no payable amount");
        }
        if (amountTenge < rule.minOrderTenge()) {
            throw new PromoRejection("min_order", "The amount is below the promo minimum");
        }
        long raw = switch (rule.kind()) {
            case "fixed" -> rule.value();
            case "percent" -> Math.multiplyExact(amountTenge, rule.value()) / 100;
            default -> throw new PromoRejection("invalid_rule", "Unknown promo kind");
        };
        if (rule.maxDiscountTenge() != null) {
            raw = Math.min(raw, rule.maxDiscountTenge());
        }
        long discount = Math.min(raw, amountTenge - MIN_PAYABLE_TENGE);
        if (discount <= 0) {
            throw new PromoRejection("no_discount", "The promo gives no discount on this visit");
        }
        long platform = Math.multiplyExact(discount, (long) rule.platformShareBps()) / 10_000;
        return new Discount(discount, platform, discount - platform, amountTenge - discount);
    }
}
