package com.zangar.homeservices.booking.application;

import java.math.BigDecimal;
import java.util.List;

/** Control dashboard insight views (kept apart from Dtos to respect the file-size gate). */
public final class InsightsDtos {
    private InsightsDtos() {}

    public record DashboardCity(String city, long orders) {}
    /** Period insights for Control's dashboard: paid turnover (integer tenge), published-review rating and the busiest cities. */
    public record DashboardInsights(String from, String to, long paidOrders, long turnoverTenge, long reviews, BigDecimal rating,
                                    List<DashboardCity> cities) {}
}
