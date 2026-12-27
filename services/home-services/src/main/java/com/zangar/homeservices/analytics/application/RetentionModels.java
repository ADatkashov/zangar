package com.zangar.homeservices.analytics.application;

import java.util.List;
import java.util.Map;

/** Conversion funnel and retention. */
public final class RetentionModels {
    private RetentionModels() {}

    public record Funnel(long serviceViews, long bookingStarted, long requests, long paid, long completed) {}

    /** Basis points (1/100 of a percent); null when the denominator is empty. */
    public record Rates(Long conversionBps, Long retention30Bps, Long repeatBps, Long churnBps) {}

    public record Day(String day, long views, long requests, long repeatOrders, long newCustomers) {}

    public record Cohort(String cohort, long customers, Map<String, Long> retentionBps) {}

    public record Retention(String from, String to, Funnel funnel, Funnel previousFunnel, Rates rates, Rates previousRates, List<Day> series,
                            List<Cohort> cohorts, Map<String, String> definitions, boolean hasClientEvents) {}
}
