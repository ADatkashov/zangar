package com.zangar.homeservices.analytics.application;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.analytics.application.OverviewModels.Day;
import com.zangar.homeservices.analytics.application.OverviewModels.Overview;
import com.zangar.homeservices.analytics.domain.ReportFilter;
import com.zangar.homeservices.analytics.infrastructure.OverviewRepository;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.List;
import java.util.Map;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Period analytics for the Control overview, orders, clients and finance screens (slots 088, 089, 090, 094), computed on
 * read from this service's own orders and payments. Orders are those created in the period; money is that of their paid
 * payments. A customer is an order subject with at least one order that was not declined or cancelled; subjects are
 * counted, never returned.
 */
@Service
public class OverviewService {
    private static final ZoneId ZONE = WireTime.ZONE;

    private final OverviewRepository repository;

    OverviewService(OverviewRepository repository) {
        this.repository = repository;
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public Overview overview(ReportFilter f) {
        ReportFilter before = f.previous();
        return new Overview(f.from().toString(), f.to().toString(), repository.totals(f), repository.totals(before), days(f), repository.statuses(f), repository.categories(f),
                repository.cities(f), repository.customers(f, before),
                Map.of("scope", "Orders created in the period that match the filters; money is that of their paid payments",
                        "cancelled", "Cancelled or declined orders",
                        "turnover", "Paid amount before refunds",
                        "commission", "Platform commission on the paid payments",
                        "customer", "A subject with at least one order that was not declined or cancelled"));
    }

    /** One row per Almaty calendar day of the period, zero-filled. */
    private List<Day> days(ReportFilter f) {
        Map<String, long[]> orders = repository.ordersByDay(f);
        Map<String, long[]> people = repository.customersByDay(f);
        long total = repository.customersBefore(f);
        LocalDate last = f.to().minusNanos(1_000_000).atZoneSameInstant(ZONE).toLocalDate();
        List<Day> out = new java.util.ArrayList<>();
        for (LocalDate d = f.from().atZoneSameInstant(ZONE).toLocalDate(); !d.isAfter(last); d = d.plusDays(1)) {
            long[] o = orders.getOrDefault(d.toString(), new long[6]);
            long[] who = people.getOrDefault(d.toString(), new long[2]);
            total += who[1];
            out.add(new Day(d.toString(), o[0], o[1], o[2], o[3], o[4], o[5], who[1], who[0], total));
        }
        return out;
    }
}
