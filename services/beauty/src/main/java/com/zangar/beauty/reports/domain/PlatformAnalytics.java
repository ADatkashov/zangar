package com.zangar.beauty.reports.domain;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Platform figures of a period by salon-local visit date; money is what salons confirmed as received. */
public record PlatformAnalytics(
        LocalDate from, LocalDate to, String city, String currency, long uniqueClients, long returningClients,
        List<Day> days, List<Salon> topSalons) {

    public record Day(LocalDate date, long appointments, long completed, long cancelled, long declined, long noShow,
                      long receivedTenge) {}

    public record Salon(UUID partnerId, String name, long appointments, long completed, long receivedTenge) {}
}
