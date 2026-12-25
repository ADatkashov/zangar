package com.zangar.homeservices.analytics.application;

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
import org.springframework.jdbc.core.simple.JdbcClient;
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
    public record Funnel(long serviceViews, long bookingStarted, long requests, long paid, long completed) {}

    /** Basis points (1/100 of a percent); null when the denominator is empty. */
    public record Rates(Long conversionBps, Long retention30Bps, Long repeatBps, Long churnBps) {}

    public record Day(String day, long views, long requests, long repeatOrders, long newCustomers) {}

    public record Cohort(String cohort, long customers, Map<String, Long> retentionBps) {}

    public record Retention(String from, String to, Funnel funnel, Funnel previousFunnel, Rates rates, Rates previousRates, List<Day> series,
                            List<Cohort> cohorts, Map<String, String> definitions, boolean hasClientEvents) {}

    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    private static final int[] COHORT_DAYS = {7, 14, 30, 60, 90};
    private static final String ORDERS = """
            WITH o AS (SELECT consumer_subject AS s, created_at AS t FROM booking_request WHERE status NOT IN ('declined', 'cancelled')),
                 f AS (SELECT s, min(t) AS ft FROM o GROUP BY s)
            """;

    private final JdbcClient jdbc;
    private final Clock clock;

    RetentionService(JdbcClient jdbc, Clock clock) {
        this.jdbc = jdbc;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public Retention retention(OffsetDateTime from, OffsetDateTime to) {
        if (!to.isAfter(from) || Duration.between(from, to).toDays() > 366) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The reporting period is invalid");
        }
        OffsetDateTime prevFrom = from.minus(Duration.between(from, to));
        Funnel cur = funnel(from, to);
        Funnel prev = funnel(prevFrom, from);
        return new Retention(from.toString(), to.toString(), cur, prev, rates(from, to, cur), rates(prevFrom, from, prev), series(from, to), cohorts(),
                Map.of("conversion", "Booking requests divided by service views in the period",
                        "retention30", "Customers whose first order was in the period and who ordered again within 30 days (only customers older than 30 days)",
                        "repeat", "Orders in the period placed by a customer who had an earlier order, divided by all orders",
                        "churn", "Customers with an order in the previous period and none in this period, divided by customers of the previous period",
                        "cohortDay", "Day N = the customer ordered again in the 7 days starting N days after the first order; day 0 is 100% by definition"),
                cur.serviceViews() > 0 || cur.bookingStarted() > 0);
    }

    private Funnel funnel(OffsetDateTime from, OffsetDateTime to) {
        long[] ev = jdbc.sql("""
                SELECT count(*) FILTER (WHERE name = 'service_viewed'), count(*) FILTER (WHERE name = 'booking_started')
                FROM mkt_event WHERE occurred_at >= :f AND occurred_at < :t AND name IN ('service_viewed', 'booking_started')""")
                .param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
        long[] orders = jdbc.sql("""
                SELECT (SELECT count(*) FROM booking_request WHERE created_at >= :f AND created_at < :t),
                       (SELECT count(DISTINCT order_id) FROM payment_intent WHERE status IN ('succeeded', 'partially_refunded') AND created_at >= :f AND created_at < :t),
                       (SELECT count(*) FROM booking_request WHERE status = 'completed' AND completed_at >= :f AND completed_at < :t)""")
                .param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2), rs.getLong(3)}).single();
        return new Funnel(ev[0], ev[1], orders[0], orders[1], orders[2]);
    }

    private static Long bps(long num, long den) {
        return den > 0 ? num * 10_000 / den : null;
    }

    private Rates rates(OffsetDateTime from, OffsetDateTime to, Funnel funnel) {
        OffsetDateTime now = OffsetDateTime.now(clock);
        long[] ret = jdbc.sql(ORDERS + """
                SELECT count(*) FILTER (WHERE ft + interval '30 days' <= :now),
                       count(*) FILTER (WHERE ft + interval '30 days' <= :now
                                        AND EXISTS (SELECT 1 FROM o WHERE o.s = f.s AND o.t > f.ft AND o.t <= f.ft + interval '30 days'))
                FROM f WHERE ft >= :f AND ft < :t""")
                .param("now", now).param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
        long[] rep = jdbc.sql(ORDERS + """
                SELECT count(*), count(*) FILTER (WHERE o.t > f.ft) FROM o JOIN f ON f.s = o.s WHERE o.t >= :f AND o.t < :t""")
                .param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
        OffsetDateTime before = from.minus(Duration.between(from, to));
        long[] churn = jdbc.sql(ORDERS + """
                SELECT count(*), count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM o WHERE o.s = p.s AND o.t >= :f AND o.t < :t))
                FROM (SELECT DISTINCT s FROM o WHERE t >= :pf AND t < :f) p""")
                .param("pf", before).param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
        return new Rates(bps(funnel.requests(), funnel.serviceViews()), bps(ret[1], ret[0]), bps(rep[1], rep[0]), bps(churn[1], churn[0]));
    }

    private List<Day> series(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql(ORDERS + """
                , days AS (SELECT d::date AS day FROM generate_series((CAST(:f AS timestamptz) AT TIME ZONE 'Asia/Almaty')::date,
                           ((CAST(:t AS timestamptz) - interval '1 second') AT TIME ZONE 'Asia/Almaty')::date, interval '1 day') d),
                ev AS (SELECT (occurred_at AT TIME ZONE 'Asia/Almaty')::date AS day, count(*) AS n FROM mkt_event
                       WHERE name = 'service_viewed' AND occurred_at >= :f AND occurred_at < :t GROUP BY 1),
                ord AS (SELECT (b.created_at AT TIME ZONE 'Asia/Almaty')::date AS day, count(*) AS n FROM booking_request b
                        WHERE b.created_at >= :f AND b.created_at < :t GROUP BY 1),
                rep AS (SELECT (o.t AT TIME ZONE 'Asia/Almaty')::date AS day, count(*) FILTER (WHERE o.t > f.ft) AS repeat_n,
                               count(*) FILTER (WHERE o.t = f.ft) AS new_n
                        FROM o JOIN f ON f.s = o.s WHERE o.t >= :f AND o.t < :t GROUP BY 1)
                SELECT days.day::text, coalesce(ev.n, 0), coalesce(ord.n, 0), coalesce(rep.repeat_n, 0), coalesce(rep.new_n, 0)
                FROM days LEFT JOIN ev USING (day) LEFT JOIN ord USING (day) LEFT JOIN rep USING (day) ORDER BY days.day LIMIT 400""")
                .param("f", from).param("t", to)
                .query((rs, n) -> new Day(rs.getString(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5))).list();
    }

    /** The last six monthly cohorts by the month of the customer's first order. */
    private List<Cohort> cohorts() {
        LocalDate thisMonth = LocalDate.now(clock.withZone(ZONE)).withDayOfMonth(1);
        OffsetDateTime since = thisMonth.minusMonths(5).atStartOfDay(ZONE).toOffsetDateTime();
        String windows = java.util.Arrays.stream(COHORT_DAYS).mapToObj(d -> "count(*) FILTER (WHERE EXISTS (SELECT 1 FROM o WHERE o.s = c.s AND o.t >= c.ft + interval '%d days' AND o.t < c.ft + interval '%d days'))"
                .formatted(d, d + 7)).collect(java.util.stream.Collectors.joining(", "));
        return jdbc.sql(ORDERS + ", c AS (SELECT s, ft, date_trunc('month', ft AT TIME ZONE 'Asia/Almaty')::date AS cohort FROM f WHERE ft >= :since) "
                        + "SELECT cohort, count(*), " + windows + " FROM c GROUP BY cohort ORDER BY cohort DESC")
                .param("since", since).query((rs, n) -> cohort(rs)).list();
    }

    private Cohort cohort(java.sql.ResultSet rs) throws java.sql.SQLException {
        LocalDate month = rs.getObject(1, LocalDate.class);
        long customers = rs.getLong(2);
        Instant end = month.plusMonths(1).atStartOfDay(ZONE).toInstant();
        Map<String, Long> out = new LinkedHashMap<>();
        out.put("0", customers > 0 ? 10_000L : null);
        for (int i = 0; i < COHORT_DAYS.length; i++) {
            boolean mature = !end.plus(Duration.ofDays(COHORT_DAYS[i] + 7L)).isAfter(clock.instant());
            out.put(String.valueOf(COHORT_DAYS[i]), mature ? bps(rs.getLong(3 + i), customers) : null);
        }
        return new Cohort(month.toString().substring(0, 7), customers, out);
    }
}
