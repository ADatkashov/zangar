package com.zangar.homeservices.marketing.domain;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

/** Small groups are merged into one row so that a report row cannot identify a person. */
public final class AttributionRules {
    private AttributionRules() {}

    public record Row(String source, String medium, UUID campaignId, long orders, long customers, long revenueTenge) {}

    /** {@code attributedOrders} counts the orders of every input row, merged or not. */
    public record Merged(List<Row> rows, long attributedOrders) {}

    public static Merged mergeSmallGroups(List<Row> raw, int minGroup) {
        List<Row> rows = new ArrayList<>();
        long smallOrders = 0, smallCustomers = 0, smallRevenue = 0, attributed = 0;
        for (Row r : raw) {
            attributed += r.orders();
            if (r.customers() < minGroup) {
                smallOrders += r.orders(); smallCustomers += r.customers(); smallRevenue += r.revenueTenge();
            } else {
                rows.add(r);
            }
        }
        if (smallOrders > 0) rows.add(new Row("(small groups)", "none", null, smallOrders, smallCustomers, smallRevenue));
        return new Merged(rows, attributed);
    }
}
