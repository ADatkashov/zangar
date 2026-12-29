package com.zangar.beauty.reports.application;

import java.util.List;
import com.zangar.beauty.reports.domain.FinanceReport;
import com.zangar.beauty.reports.domain.PlatformAnalytics;
import com.zangar.beauty.reports.domain.ReportPeriod;
import com.zangar.beauty.reports.infrastructure.ReportRepository;
import java.time.Clock;
import java.time.LocalDate;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/** Salon finance report and Control analytics, each read from one database snapshot. */
@Service
public class ReportService {
    static final int TOP_SALONS = 20;
    private static final String CURRENCY = "KZT";

    private final ReportRepository reports;
    private final Clock clock;

    ReportService(ReportRepository reports, Clock clock) {
        this.reports = reports;
        this.clock = clock;
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public FinanceReport finance(UUID partnerId, LocalDate from, LocalDate to) {
        ReportPeriod period = ReportPeriod.of(from, to, LocalDate.now(clock));
        var statuses = reports.statusCounts(partnerId, period);
        var totals = reports.totals(partnerId, period);
        var received = reports.received(partnerId, period);
        var clients = reports.clients(partnerId, null, period);
        return new FinanceReport(period.from(), period.to(), CURRENCY,
                statuses.values().stream().mapToLong(Long::longValue).sum(), statuses, totals.completedVisits(),
                totals.completedValue(), received.payments(), received.amount(), totals.unpaidVisits(),
                totals.unpaidValue(), clients.unique(), clients.returning(), reports.days(partnerId, period),
                reports.specialists(partnerId, period), reports.services(partnerId, period));
    }

    /** One shard's share of the platform figures, with the clients behind its counts. */
    record Part(PlatformAnalytics figures, List<ReportRepository.ClientSubject> clients) {}

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    Part part(LocalDate from, LocalDate to) {
        return new Part(analytics(from, to, null),
                reports.clientSubjects(null, ReportPeriod.of(from, to, LocalDate.now(clock))));
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public PlatformAnalytics analytics(LocalDate from, LocalDate to, String city) {
        ReportPeriod period = ReportPeriod.of(from, to, LocalDate.now(clock));
        var clients = reports.clients(null, city, period);
        return new PlatformAnalytics(period.from(), period.to(), city, CURRENCY, clients.unique(), clients.returning(),
                reports.platformDays(city, period), reports.topSalons(city, period, TOP_SALONS));
    }
}
