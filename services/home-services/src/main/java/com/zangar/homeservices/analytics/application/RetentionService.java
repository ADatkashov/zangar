package com.zangar.homeservices.analytics.application;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.analytics.application.RetentionModels.Cohort;
import com.zangar.homeservices.analytics.application.RetentionModels.Funnel;
import com.zangar.homeservices.analytics.application.RetentionModels.Rates;
import com.zangar.homeservices.analytics.application.RetentionModels.Retention;
import com.zangar.homeservices.analytics.infrastructure.RetentionRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Conversion funnel and customer retention (slot 095), computed on read from first-party data only: client funnel events
 * (service_viewed, booking_started), booking requests and paid payment intents. An "order" for repeat/retention purposes is
 * a booking request that was not declined or cancelled; customers are identified by the order's subject and are never
 * returned. A rate that has no denominator (or whose cohort is too young) is null, never zero.
 */
@Service
public class RetentionService {
    private static final ZoneId ZONE = WireTime.ZONE;
    private static final int[] COHORT_DAYS = {7, 14, 30, 60, 90};
    private final RetentionRepository repository;
    private final Clock clock;

    RetentionService(RetentionRepository repository, Clock clock) {
        this.repository = repository;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public Retention retention(OffsetDateTime from, OffsetDateTime to) {
        if (!to.isAfter(from) || Duration.between(from, to).toDays() > 366) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The reporting period is invalid");
        }
        OffsetDateTime prevFrom = from.minus(Duration.between(from, to));
        Funnel cur = repository.funnel(from, to);
        Funnel prev = repository.funnel(prevFrom, from);
        return new Retention(from.toString(), to.toString(), cur, prev, rates(from, to, cur), rates(prevFrom, from, prev), repository.series(from, to), cohorts(),
                Map.of("conversion", "Booking requests divided by service views in the period; not reported when there are more requests than recorded views",
                        "retention30", "Customers whose first order was in the period and who ordered again within 30 days (only customers older than 30 days)",
                        "repeat", "Orders in the period placed by a customer who had an earlier order, divided by all orders",
                        "churn", "Customers with an order in the previous period and none in this period, divided by customers of the previous period",
                        "cohortMonth", "Month N = the customer ordered again in the Nth calendar month after the month of the first order",
                        "cohortDay", "Day N = the customer ordered again in the 7 days starting N days after the first order; day 0 is 100% by definition"),
                cur.serviceViews() > 0 || cur.bookingStarted() > 0);
    }

    private static Long bps(long num, long den) {
        return den > 0 ? num * 10_000 / den : null;
    }

    /**
     * Views are app events (not sent without consent, or for orders made outside the service screen), requests are
     * orders: with more requests than views the views are incomplete and their ratio means nothing.
     */
    static Long conversionBps(long requests, long views) {
        return requests > views ? null : bps(requests, views);
    }

    private Rates rates(OffsetDateTime from, OffsetDateTime to, Funnel funnel) {
        OffsetDateTime now = OffsetDateTime.now(clock);
        long[] ret = repository.retained30(now, from, to);
        long[] rep = repository.repeatOrders(from, to);
        OffsetDateTime before = from.minus(Duration.between(from, to));
        long[] churn = repository.churn(before, from, to);
        return new Rates(conversionBps(funnel.requests(), funnel.serviceViews()), bps(ret[1], ret[0]), bps(rep[1], rep[0]), bps(churn[1], churn[0]));
    }

    /** The last six monthly cohorts by the month of the customer's first order. */
    private List<Cohort> cohorts() {
        LocalDate thisMonth = LocalDate.now(clock.withZone(ZONE)).withDayOfMonth(1);
        OffsetDateTime since = thisMonth.minusMonths(5).atStartOfDay(ZONE).toOffsetDateTime();
        return repository.cohorts(since, COHORT_DAYS).stream().map(this::cohort).toList();
    }

    private Cohort cohort(RetentionRepository.CohortRow row) {
        LocalDate month = row.month();
        long customers = row.customers();
        Instant end = month.plusMonths(1).atStartOfDay(ZONE).toInstant();
        Map<String, Long> out = new LinkedHashMap<>();
        out.put("0", customers > 0 ? 10_000L : null);
        for (int i = 0; i < COHORT_DAYS.length; i++) {
            boolean mature = !end.plus(Duration.ofDays(COHORT_DAYS[i] + 7L)).isAfter(clock.instant());
            out.put(String.valueOf(COHORT_DAYS[i]), mature ? bps(row.returned()[i], customers) : null);
        }
        LocalDate thisMonth = LocalDate.now(clock.withZone(ZONE)).withDayOfMonth(1);
        Map<String, Long> months = new LinkedHashMap<>();
        for (int m = 1; m <= RetentionRepository.COHORT_MONTHS; m++) {
            months.put(String.valueOf(m), month.plusMonths(m).isBefore(thisMonth) ? bps(row.returnedMonth()[m - 1], customers) : null);
        }
        return new Cohort(month.toString().substring(0, 7), customers, out, months);
    }
}
