package com.zangar.beauty.oversight.domain;

import java.util.function.ToLongFunction;
import java.util.LinkedHashMap;
import java.util.List;
import java.time.LocalDate;
import java.util.Map;

/**
 * Dashboard figures of a period of salon-local dates, both inclusive. Appointments are counted by visit date; money
 * only from direct payments the salon confirmed in the period (ZANGAR moves no money and takes no commission).
 */
public record ControlSummary(
        LocalDate from, LocalDate to, String city, long appointmentsTotal, Map<String, Long> appointmentsByStatus,
        long confirmedPayments, long confirmedRevenueTenge, String currency, long partners, long suspendedPartners,
        long specialists, long suspendedSpecialists, long services, long suspendedServices, long unpublishedReviews) {

    /** The summary of the whole platform from the summaries of its shards. */
    public static ControlSummary total(List<ControlSummary> parts) {
        ControlSummary first = parts.getFirst();
        Map<String, Long> statuses = new LinkedHashMap<>();
        parts.forEach(p -> p.appointmentsByStatus().forEach((status, n) -> statuses.merge(status, n, Long::sum)));
        return new ControlSummary(first.from(), first.to(), first.city(), sum(parts, ControlSummary::appointmentsTotal),
                statuses, sum(parts, ControlSummary::confirmedPayments), sum(parts, ControlSummary::confirmedRevenueTenge),
                first.currency(), sum(parts, ControlSummary::partners), sum(parts, ControlSummary::suspendedPartners),
                sum(parts, ControlSummary::specialists), sum(parts, ControlSummary::suspendedSpecialists),
                sum(parts, ControlSummary::services), sum(parts, ControlSummary::suspendedServices),
                sum(parts, ControlSummary::unpublishedReviews));
    }

    private static long sum(List<ControlSummary> parts, ToLongFunction<ControlSummary> value) {
        return parts.stream().mapToLong(value).sum();
    }
}
