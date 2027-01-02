package com.zangar.homeservices.marketing.application.control;

import java.util.List;
import java.util.Map;
import com.zangar.homeservices.marketing.application.control.OverviewModels.Unavailable;

/** Growth analytics results. A {@code null} number is suppressed (small group) or listed in {@code unavailable}. */
public final class AnalyticsModels {
    private AnalyticsModels() {}

    public record Scope(String from, String to, String city, int minGroupSize, Map<String, String> definitions) {}

    /** {@code records}: orders, companies or specialists at the step; {@code people}: distinct customers where that applies. */
    public record Step(String key, Long records, Long people) {}

    public record Funnel(String key, List<Step> steps) {}

    public record Funnels(Scope scope, List<Funnel> funnels, List<Unavailable> unavailable) {}

    public record CohortMonth(int offset, Long customers, Long rateBps) {}

    public record Cohort(String month, Long size, List<CohortMonth> months) {}

    public record Retention(Scope scope, List<Cohort> cohorts) {}

    public record RepeatRate(Long customers, Long repeatCustomers, Long rateBps) {}

    public record TimeToFirstOrder(Long customers, Long medianHours) {}

    public record ActiveCustomers(String asOf, Long daily, Long weekly, Long monthly) {}

    public record Summary(Scope scope, RepeatRate repeat, TimeToFirstOrder timeToFirstOrder, ActiveCustomers activeCustomers,
                          Long bannerCtrBps, List<Unavailable> unavailable) {}

    /** Value agreed on orders (approved estimates, else a fixed price). It is not money received and not ZANGAR revenue. */
    public record ServiceValue(Long orders, Long ordersWithoutPrice, Long valueTenge) {}

    /** Payments recorded by the service; in {@code direct} mode they are statements of the business, money never reaches ZANGAR. */
    public record Payments(String mode, Long payments, Long amountTenge, Long refundedTenge) {}

    public record Revenue(Scope scope, ServiceValue statedServiceValue, ServiceValue completedServiceValue, Payments confirmedPayments,
                          List<Payments> confirmedPaymentsByMode, Long platformRevenueTenge) {}

    public record CitySupplyDemand(String city, long activeOffers, long partners, long activeSpecialists, Long orders,
                                   Long completedOrders, Long customers, Long ordersPerSpecialistX100) {}

    public record SupplyDemand(Scope scope, List<CitySupplyDemand> cities) {}
}
