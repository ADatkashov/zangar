package com.zangar.homeservices.marketing.domain;

/**
 * The only place where a promo discount is computed. Pure integer-tenge arithmetic (no floating point, no I/O) so it can be
 * tested exhaustively. Rounding: percent discounts round DOWN to whole tenge (the customer never receives more than the rule
 * states); the funding split rounds the platform part down and gives the remainder to the partner, so the parts always sum
 * to the discount exactly.
 */
public final class PromoCalculator {
    /** The customer always pays at least this much; a discount can never make an order free or negative. */
    public static final long MIN_PAYABLE_TENGE = 1;

    private PromoCalculator() {}

    public record Rule(String kind, long value, long minOrderTenge, Long maxDiscountTenge, int platformShareBps) {}

    public record Discount(long discountTenge, long platformFundedTenge, long partnerFundedTenge, long payableTenge) {}

    public static Discount compute(Rule rule, long orderAmountTenge) {
        if (orderAmountTenge <= 0) {
            throw new PromoRejection("invalid_amount", "Order has no payable amount");
        }
        if (orderAmountTenge < rule.minOrderTenge()) {
            throw new PromoRejection("min_order", "Order amount is below the promo minimum");
        }
        long raw = switch (rule.kind()) {
            case "fixed" -> rule.value();
            case "percent" -> Math.multiplyExact(orderAmountTenge, rule.value()) / 100;
            default -> throw new PromoRejection("invalid_rule", "Unknown promo kind");
        };
        if (rule.maxDiscountTenge() != null) {
            raw = Math.min(raw, rule.maxDiscountTenge());
        }
        long discount = Math.min(raw, orderAmountTenge - MIN_PAYABLE_TENGE);
        if (discount <= 0) {
            throw new PromoRejection("no_discount", "The promo gives no discount on this order");
        }
        long platform = Math.multiplyExact(discount, (long) rule.platformShareBps()) / 10_000;
        return new Discount(discount, platform, discount - platform, orderAmountTenge - discount);
    }
}
