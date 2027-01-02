package com.zangar.beauty.reports.domain;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/**
 * A salon's figures for a period. Visits are counted by visit date. {@code completedValueTenge} is the booked
 * price of completed visits less the salon's own promo discounts, a minimum where the price is "from"; the per-service
 * figures stay at list price. {@code receivedTenge} is what the salon itself
 * confirmed as paid in the period; ZANGAR moves no money and takes no commission. Unpaid means a completed visit
 * of the period without a confirmed payment. Clients appear only as counts.
 */
public record FinanceReport(
        LocalDate from, LocalDate to, String currency, long appointmentsTotal, Map<String, Long> appointmentsByStatus,
        long completedVisits, long completedValueTenge, long receivedPayments, long receivedTenge, long unpaidVisits,
        long unpaidValueTenge, long uniqueClients, long returningClients, List<Day> days,
        List<Specialist> specialists, List<Service> services) {

    public record Day(LocalDate date, long appointments, long completedVisits, long completedValueTenge,
                      long receivedTenge) {}

    /** {@code specialistId} and name are null for completed visits without a master. */
    public record Specialist(UUID specialistId, String name, long completedVisits, long bookedMinutes,
                             long completedValueTenge, long receivedTenge) {}

    public record Service(UUID serviceId, String title, long completedCount, long completedValueTenge) {}
}
