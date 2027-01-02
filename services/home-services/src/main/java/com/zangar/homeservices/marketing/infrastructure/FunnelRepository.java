package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read-only funnel counts and supply/demand over orders, partners and specialists. Aggregates only, no identities. */
@Repository
public class FunnelRepository {
    /** True when the partner {@code p.id} has an offer in the city, or names it in its profile. */
    private static final String PARTNER_IN_CITY = "(CAST(:city AS text) IS NULL OR p.city = CAST(:city AS text)"
            + " OR EXISTS (SELECT 1 FROM service_offer so WHERE so.partner_id = p.id AND so.city = CAST(:city AS text)))";

    public record StepCount(String key, long records, long people) {}

    public record CityRow(String city, long offers, long partners, long specialists, long orders, long completed, long customers) {}

    private final JdbcClient jdbc;

    FunnelRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Orders created in the period, followed to their current state. Each step is a subset of the one before. */
    public List<StepCount> orderFunnel(OffsetDateTime from, OffsetDateTime to, String city) {
        return jdbc.sql("""
                WITH o AS (
                    SELECT b.consumer_subject AS s,
                           (b.status = 'completed' OR EXISTS (SELECT 1 FROM booking_event e WHERE e.booking_id = b.id AND e.to_status = 'confirmed')) AS confirmed,
                           b.status = 'completed' AS completed,
                           b.status = 'completed' AND EXISTS (SELECT 1 FROM payment_intent p WHERE p.order_id = b.id
                               AND p.status IN ('succeeded', 'partially_refunded')) AS paid
                    FROM booking_request b
                    WHERE b.created_at >= :f AND b.created_at < :t
                      AND (CAST(:city AS text) IS NULL OR b.city_id = city_id_of(CAST(:city AS text))))
                SELECT step.key, count(*) FILTER (WHERE step.hit), count(DISTINCT o.s) FILTER (WHERE step.hit)
                FROM (VALUES (1, 'order_created'), (2, 'order_confirmed'), (3, 'order_completed'), (4, 'order_paid')) AS k(n, key)
                LEFT JOIN o ON true
                LEFT JOIN LATERAL (SELECT k.key, CASE k.n WHEN 1 THEN o.s IS NOT NULL WHEN 2 THEN o.confirmed WHEN 3 THEN o.completed ELSE o.paid END AS hit) step ON true
                GROUP BY k.n, step.key ORDER BY k.n""")
                .param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new StepCount(rs.getString(1), rs.getLong(2), rs.getLong(3))).list();
    }

    /** Distinct subjects per client-reported app step; a step without any recorded event is absent. */
    public List<StepCount> appSteps(OffsetDateTime from, OffsetDateTime to, String city, List<String> names) {
        return jdbc.sql("""
                SELECT name, count(*), count(DISTINCT subject_hash) FROM mkt_event
                WHERE name IN (:names) AND occurred_at >= :f AND occurred_at < :t AND subject_hash IS NOT NULL
                  AND service IS DISTINCT FROM 'beauty'
                  AND (CAST(:city AS text) IS NULL OR city = CAST(:city AS text))
                GROUP BY name""").param("names", names).param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new StepCount(rs.getString(1), rs.getLong(2), rs.getLong(3))).list();
    }

    /** Onboarding applications started in the period (first recorded event). */
    public List<StepCount> applicationFunnel(OffsetDateTime from, OffsetDateTime to, String city) {
        return jdbc.sql("""
                WITH a AS (
                    SELECT a.id,
                           EXISTS (SELECT 1 FROM business_application_event e WHERE e.application_id = a.id AND e.status = 'SUBMITTED') AS submitted,
                           a.status IN ('APPROVED', 'ACTIVE') AS approved, a.status = 'ACTIVE' AS active
                    FROM business_application a
                    JOIN (SELECT application_id, min(occurred_at) AS started FROM business_application_event GROUP BY application_id) s
                      ON s.application_id = a.id
                    WHERE s.started >= :f AND s.started < :t AND (CAST(:city AS text) IS NULL OR a.city = CAST(:city AS text)))
                SELECT key, n FROM (
                    SELECT 1 AS o, 'application_started' AS key, count(*) AS n FROM a
                    UNION ALL SELECT 2, 'application_submitted', count(*) FILTER (WHERE submitted) FROM a
                    UNION ALL SELECT 3, 'application_approved', count(*) FILTER (WHERE approved) FROM a
                    UNION ALL SELECT 4, 'application_activated', count(*) FILTER (WHERE active) FROM a) x ORDER BY o""")
                .param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new StepCount(rs.getString(1), rs.getLong(2), 0)).list();
    }

    /** Companies created in the period, whatever way they were onboarded. */
    public List<StepCount> partnerFunnel(OffsetDateTime from, OffsetDateTime to, String city) {
        return jdbc.sql("""
                WITH c AS (
                    SELECT EXISTS (SELECT 1 FROM service_offer o WHERE o.partner_id = p.id) AS offer,
                           EXISTS (SELECT 1 FROM booking_request b WHERE b.partner_id = p.id) AS ordered,
                           EXISTS (SELECT 1 FROM booking_request b WHERE b.partner_id = p.id AND b.status = 'completed') AS completed
                    FROM partner p WHERE p.created_at >= :f AND p.created_at < :t AND """ + " " + PARTNER_IN_CITY + """
                )
                SELECT key, n FROM (
                    SELECT 1 AS o, 'partner_created' AS key, count(*) AS n FROM c
                    UNION ALL SELECT 2, 'partner_with_offer', count(*) FILTER (WHERE offer) FROM c
                    UNION ALL SELECT 3, 'partner_first_order', count(*) FILTER (WHERE offer AND ordered) FROM c
                    UNION ALL SELECT 4, 'partner_first_completed_order', count(*) FILTER (WHERE offer AND completed) FROM c) x ORDER BY o""")
                .param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new StepCount(rs.getString(1), rs.getLong(2), 0)).list();
    }

    /** Specialists added in the period. */
    public List<StepCount> specialistFunnel(OffsetDateTime from, OffsetDateTime to, String city) {
        return jdbc.sql("""
                WITH s AS (
                    SELECT s.subject IS NOT NULL AS linked,
                           EXISTS (SELECT 1 FROM booking_request b WHERE b.specialist_id = s.id) AS assigned,
                           EXISTS (SELECT 1 FROM booking_request b WHERE b.specialist_id = s.id AND b.status = 'completed') AS completed
                    FROM specialist s JOIN partner p ON p.id = s.partner_id
                    WHERE s.created_at >= :f AND s.created_at < :t AND """ + " " + PARTNER_IN_CITY + """
                )
                SELECT key, n FROM (
                    SELECT 1 AS o, 'specialist_added' AS key, count(*) AS n FROM s
                    UNION ALL SELECT 2, 'specialist_account_linked', count(*) FILTER (WHERE linked) FROM s
                    UNION ALL SELECT 3, 'specialist_first_job', count(*) FILTER (WHERE linked AND assigned) FROM s
                    UNION ALL SELECT 4, 'specialist_first_completed_job', count(*) FILTER (WHERE linked AND completed) FROM s) x ORDER BY o""")
                .param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new StepCount(rs.getString(1), rs.getLong(2), 0)).list();
    }

    /** Current supply (published offers, their companies and active specialists) against orders created in the period. */
    public List<CityRow> supplyDemand(OffsetDateTime from, OffsetDateTime to, String city) {
        return jdbc.sql("""
                WITH live AS (SELECT city, partner_id FROM service_offer WHERE active AND archived_at IS NULL),
                offers AS (SELECT city, count(*) AS offers, count(DISTINCT partner_id) AS partners FROM live GROUP BY city),
                crew AS (SELECT l.city, count(DISTINCT s.id) AS n FROM live l
                         JOIN specialist s ON s.partner_id = l.partner_id AND s.active AND NOT s.restricted GROUP BY l.city),
                names AS (SELECT city AS slug FROM service_offer UNION SELECT slug FROM city),
                demand AS (SELECT coalesce(n.slug, 'unknown') AS city, count(*) AS orders,
                                  count(*) FILTER (WHERE b.status = 'completed') AS completed, count(DISTINCT b.consumer_subject) AS customers
                           FROM booking_request b LEFT JOIN names n ON city_id_of(n.slug) = b.city_id
                           WHERE b.created_at >= :f AND b.created_at < :t GROUP BY 1)
                SELECT city, coalesce(offers.offers, 0), coalesce(offers.partners, 0), coalesce(crew.n, 0),
                       coalesce(demand.orders, 0), coalesce(demand.completed, 0), coalesce(demand.customers, 0)
                FROM offers FULL JOIN demand USING (city) LEFT JOIN crew USING (city)
                WHERE CAST(:city AS text) IS NULL OR city = CAST(:city AS text)
                ORDER BY 5 DESC, 2 DESC, 1 LIMIT 500""")
                .param("f", from).param("t", to).param("city", city)
                .query((rs, n) -> new CityRow(rs.getString(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5), rs.getLong(6), rs.getLong(7)))
                .list();
    }
}
