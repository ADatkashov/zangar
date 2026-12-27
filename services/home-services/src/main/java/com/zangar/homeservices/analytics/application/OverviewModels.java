package com.zangar.homeservices.analytics.application;

import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Period analytics as shown to Control. */
public final class OverviewModels {
    private OverviewModels() {}

    public record Totals(long orders, long completed, long inProgress, long cancelled, long paidOrders, long turnoverTenge,
                         long commissionTenge, long refundedTenge) {}

    public record Day(String day, long orders, long completed, long cancelled, long turnoverTenge, long commissionTenge,
                      long refundedTenge, long newCustomers, long activeCustomers, long totalCustomers) {}

    public record Status(String status, long orders) {}

    public record Category(UUID id, String titleRu, String titleKk, String titleEn, long orders, long turnoverTenge, long commissionTenge) {}

    public record City(String city, long orders) {}

    /** Averages are null when there is no customer they can be computed from. */
    public record Customers(long total, long active, long added, long previousActive, long previousAdded, long oneOrder,
                            long twoOrders, long threeOrMore, long inactive90Days, Long avgOrdersHundredths,
                            Long avgIntervalDaysTenths) {}

    public record Overview(String from, String to, Totals totals, Totals previous, List<Day> days, List<Status> statuses,
                           List<Category> categories, List<City> cities, Customers customers, Map<String, String> definitions) {}
}
