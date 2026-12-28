package com.zangar.beauty.oversight.domain;

import java.time.LocalDate;
import java.util.Map;

/**
 * Dashboard figures of a period of salon-local dates, both inclusive. Appointments are counted by visit date; money
 * only from direct payments the salon confirmed in the period (ZANGAR moves no money and takes no commission).
 */
public record ControlSummary(
        LocalDate from, LocalDate to, String city, long appointmentsTotal, Map<String, Long> appointmentsByStatus,
        long confirmedPayments, long confirmedRevenueTenge, String currency, long partners, long suspendedPartners,
        long specialists, long suspendedSpecialists, long services, long suspendedServices, long unpublishedReviews) {}
