package com.zangar.homeservices.analytics.infrastructure;

import com.zangar.homeservices.analytics.application.RetentionModels.Day;
import com.zangar.homeservices.analytics.application.RetentionModels.Funnel;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Funnel events, booking requests and paid intents behind conversion and retention. */
@Repository
public class RetentionRepository {
    private static final String ORDERS = """
            WITH o AS (SELECT consumer_subject AS s, created_at AS t FROM booking_request WHERE status NOT IN ('declined', 'cancelled')),
                 f AS (SELECT s, min(t) AS ft FROM o GROUP BY s)
            """;

    private final JdbcClient jdbc;

    RetentionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Funnel funnel(OffsetDateTime from, OffsetDateTime to) {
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

    /** Customers old enough to judge, and those of them who ordered again within 30 days. */
    public long[] retained30(OffsetDateTime now, OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql(ORDERS + """
                SELECT count(*) FILTER (WHERE ft + interval '30 days' <= :now),
                       count(*) FILTER (WHERE ft + interval '30 days' <= :now
                                        AND EXISTS (SELECT 1 FROM o WHERE o.s = f.s AND o.t > f.ft AND o.t <= f.ft + interval '30 days'))
                FROM f WHERE ft >= :f AND ft < :t""")
                .param("now", now).param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
    }

    /** All orders of the period and those placed by a returning customer. */
    public long[] repeatOrders(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql(ORDERS + """
                SELECT count(*), count(*) FILTER (WHERE o.t > f.ft) FROM o JOIN f ON f.s = o.s WHERE o.t >= :f AND o.t < :t""")
                .param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
    }

    /** Customers of the previous period and those of them absent in this one. */
    public long[] churn(OffsetDateTime before, OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql(ORDERS + """
                SELECT count(*), count(*) FILTER (WHERE NOT EXISTS (SELECT 1 FROM o WHERE o.s = p.s AND o.t >= :f AND o.t < :t))
                FROM (SELECT DISTINCT s FROM o WHERE t >= :pf AND t < :f) p""")
                .param("pf", before).param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
    }

    public List<Day> series(OffsetDateTime from, OffsetDateTime to) {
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

    /** One monthly cohort: size and, per window, how many ordered again in it. */
    public record CohortRow(LocalDate month, long customers, long[] returned, long[] returnedMonth) {}

    /** Calendar months after the first-order month that the monthly cohorts report. */
    public static final int COHORT_MONTHS = 3;

    public List<CohortRow> cohorts(OffsetDateTime since, int[] cohortDays) {
        String windows = java.util.Arrays.stream(cohortDays).mapToObj(d -> "count(*) FILTER (WHERE EXISTS (SELECT 1 FROM o WHERE o.s = c.s AND o.t >= c.ft + interval '%d days' AND o.t < c.ft + interval '%d days'))"
                .formatted(d, d + 7)).collect(java.util.stream.Collectors.joining(", "));
        String months = java.util.stream.IntStream.rangeClosed(1, COHORT_MONTHS).mapToObj(m ->
                        ("count(*) FILTER (WHERE EXISTS (SELECT 1 FROM o WHERE o.s = c.s AND date_trunc('month', o.t AT TIME ZONE 'Asia/Almaty') = c.cohort + interval '%d months'))")
                                .formatted(m))
                .collect(java.util.stream.Collectors.joining(", "));
        return jdbc.sql(ORDERS + ", c AS (SELECT s, ft, date_trunc('month', ft AT TIME ZONE 'Asia/Almaty')::date AS cohort FROM f WHERE ft >= :since) "
                        + "SELECT cohort, count(*), " + windows + ", " + months + " FROM c GROUP BY cohort ORDER BY cohort DESC")
                .param("since", since).query((rs, n) -> {
                    long[] returned = new long[cohortDays.length];
                    for (int i = 0; i < cohortDays.length; i++) returned[i] = rs.getLong(3 + i);
                    long[] returnedMonth = new long[COHORT_MONTHS];
                    for (int i = 0; i < COHORT_MONTHS; i++) returnedMonth[i] = rs.getLong(3 + cohortDays.length + i);
                    return new CohortRow(rs.getObject(1, LocalDate.class), rs.getLong(2), returned, returnedMonth);
                }).list();
    }
}
