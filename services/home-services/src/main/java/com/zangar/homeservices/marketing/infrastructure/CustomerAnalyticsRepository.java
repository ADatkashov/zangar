package com.zangar.homeservices.marketing.infrastructure;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read-only customer aggregates: repeat orders, cohorts, time to first order and active customers. Aggregates only. */
@Repository
public class CustomerAnalyticsRepository {
    private static final String COMPLETED = """
            done AS (SELECT b.consumer_subject AS s, coalesce(b.completed_at, b.updated_at) AS at FROM booking_request b
                     WHERE b.status = 'completed' AND (CAST(:city AS text) IS NULL OR b.city_id = city_id_of(CAST(:city AS text))))""";

    public record Repeat(long customers, long repeating) {}

    public record FirstOrder(long customers, long medianHours) {}

    /** Customers of the cohort month with a completed order {@code offset} months later. */
    public record CohortCell(LocalDate cohort, int offset, long customers) {}

    private final JdbcClient jdbc;

    CustomerAnalyticsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Customers with a completed order in the period, and those of them with two or more completed orders up to its end. */
    public Repeat repeat(OffsetDateTime from, OffsetDateTime to, String city) {
        return jdbc.sql("WITH " + COMPLETED + """
                , c AS (SELECT s, count(*) AS n, count(*) FILTER (WHERE at >= :f) AS in_period FROM done WHERE at < :t GROUP BY s)
                SELECT count(*) FILTER (WHERE in_period > 0), count(*) FILTER (WHERE in_period > 0 AND n > 1) FROM c""")
                .param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new Repeat(rs.getLong(1), rs.getLong(2))).single();
    }

    /**
     * For customers whose first order was created in the period: hours from their first recorded sign-up or app event to
     * that order. Customers without such an earlier event are not counted. {@code salt} reproduces the event subject hash.
     */
    public FirstOrder timeToFirstOrder(OffsetDateTime from, OffsetDateTime to, String city, List<String> startEvents, String salt) {
        return jdbc.sql("""
                WITH first_order AS (
                    SELECT b.consumer_subject AS s, min(b.created_at) AS at FROM booking_request b
                    WHERE (CAST(:city AS text) IS NULL OR b.city_id = city_id_of(CAST(:city AS text)))
                    GROUP BY 1 HAVING min(b.created_at) >= :f AND min(b.created_at) < :t),
                seen AS (SELECT subject_hash, min(occurred_at) AS at FROM mkt_event
                         WHERE name IN (:names) AND subject_hash IS NOT NULL GROUP BY 1),
                gap AS (SELECT extract(epoch FROM o.at - seen.at) / 3600 AS hours FROM first_order o
                        JOIN seen ON seen.subject_hash = encode(sha256(convert_to(CAST(:salt AS text) || ':' || o.s, 'UTF8')), 'hex')
                        WHERE seen.at <= o.at)
                SELECT count(*), coalesce(round(percentile_cont(0.5) WITHIN GROUP (ORDER BY hours)), 0) FROM gap""")
                .param("f", from).param("t", to).param("city", city).param("names", startEvents).param("salt", salt)
                .query((rs, n) -> new FirstOrder(rs.getLong(1), rs.getLong(2))).single();
    }

    /** Cohorts by the month (Asia/Almaty) of the first completed order, from {@code firstCohort} on. */
    public List<CohortCell> cohorts(LocalDate firstCohort, String city) {
        return jdbc.sql("WITH " + COMPLETED + """
                , m AS (SELECT DISTINCT s, date_trunc('month', at AT TIME ZONE 'Asia/Almaty')::date AS month FROM done),
                f AS (SELECT s, min(month) AS cohort FROM m GROUP BY s)
                SELECT f.cohort,
                       ((extract(year FROM m.month) - extract(year FROM f.cohort)) * 12 + extract(month FROM m.month) - extract(month FROM f.cohort))::int,
                       count(*)
                FROM f JOIN m USING (s) WHERE f.cohort >= :first GROUP BY 1, 2 ORDER BY 1, 2""")
                .param("first", firstCohort).param("city", city)
                .query((rs, n) -> new CohortCell(rs.getObject(1, LocalDate.class), rs.getInt(2), rs.getLong(3))).list();
    }

    /**
     * Distinct customers active in [from, to): they acted on an order (created, cancelled, confirmed an estimate...) or the
     * app reported one of {@code appEvents} for them. Both sources are reduced to the same salted hash before counting.
     */
    public long activeCustomers(OffsetDateTime from, OffsetDateTime to, String city, List<String> appEvents, String salt) {
        return jdbc.sql("""
                SELECT count(*) FROM (
                    SELECT encode(sha256(convert_to(CAST(:salt AS text) || ':' || e.actor_subject, 'UTF8')), 'hex') AS h
                    FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                    WHERE e.actor_role = 'consumer' AND e.created_at >= :f AND e.created_at < :t
                      AND (CAST(:city AS text) IS NULL OR b.city_id = city_id_of(CAST(:city AS text)))
                    UNION
                    SELECT subject_hash FROM mkt_event
                    WHERE name IN (:names) AND subject_hash IS NOT NULL AND occurred_at >= :f AND occurred_at < :t
                      AND (CAST(:city AS text) IS NULL OR city = CAST(:city AS text))) x""")
                .param("f", from).param("t", to).param("city", city).param("names", appEvents).param("salt", salt)
                .query(Long.class).single();
    }

    /** Banner impressions and clicks of the period. */
    public long[] bannerEvents(OffsetDateTime from, OffsetDateTime to, String city) {
        return jdbc.sql("""
                SELECT count(*) FILTER (WHERE name = 'banner_impression'), count(*) FILTER (WHERE name = 'banner_clicked') FROM mkt_event
                WHERE name IN ('banner_impression', 'banner_clicked') AND occurred_at >= :f AND occurred_at < :t
                  AND (CAST(:city AS text) IS NULL OR city = CAST(:city AS text))""")
                .param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
    }
}
