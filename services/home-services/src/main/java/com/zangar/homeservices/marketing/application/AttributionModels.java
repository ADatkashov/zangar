package com.zangar.homeservices.marketing.application;

import java.util.List;
import com.zangar.homeservices.marketing.domain.AttributionRules.Row;

/** Results of the attribution use cases. */
public final class AttributionModels {
    private AttributionModels() {}

    public record Summary(String model, String from, String to, List<Row> rows, long unattributedOrders, long totalOrders,
                          long totalRevenueTenge, String note) {}
}
