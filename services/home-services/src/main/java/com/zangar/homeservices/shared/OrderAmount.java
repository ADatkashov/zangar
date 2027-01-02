package com.zangar.homeservices.shared;

/**
 * What an order costs before discounts, as SQL over a {@code booking_request} row aliased {@code b}. An approved estimate
 * replaces the listed price; approved extra work alone is added to a fixed price. Null while no price is agreed. Payments,
 * order history, promo codes and analytics all read it, so they cannot disagree.
 */
public final class OrderAmount {
    public static final String SQL = """
            (SELECT CASE WHEN bool_or(oa.kind = 'estimate') THEN sum(oa.amount_tenge)
                         WHEN b.price_type = 'fixed' THEN b.price_from + coalesce(sum(oa.amount_tenge), 0)
                         ELSE sum(oa.amount_tenge) END
               FROM estimate oa WHERE oa.booking_id = b.id AND oa.status = 'approved')""";

    private OrderAmount() {}
}
