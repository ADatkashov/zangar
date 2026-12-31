package com.zangar.beauty.reports.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.reports.domain.FinanceReport;
import com.zangar.beauty.reports.domain.PlatformAnalytics;
import com.zangar.beauty.reports.domain.ReportPeriod;
import java.time.LocalDate;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * Read-only figures from the existing booking and payment rows. A null partner means every salon. "Clients" are
 * only counted: no subject leaves the database.
 */
@Repository
public class ReportRepository {
    /** Visits of the period with their salon-local date and confirmed payment, if any. */
    private static final String VISITS = """
            WITH visits AS (
                SELECT a.id, a.partner_id, a.specialist_id, a.status,
                       CASE WHEN a.final_price_status = 'accepted' THEN a.final_price_tenge ELSE a.price_from_tenge END
                           - coalesce(used.discount_tenge, 0) AS price_from_tenge,
                       -- A visit the salon entered has no account behind it and is nobody's "client".
                       CASE WHEN a.source = 'app' THEN a.consumer_subject END AS consumer_subject,
                       a.duration_minutes, (a.slot_start AT TIME ZONE p.timezone)::date AS day,
                       pay.amount_tenge AS paid
                FROM appointment_request a
                JOIN partner p ON p.id = a.partner_id
                LEFT JOIN appointment_payment pay ON pay.appointment_id = a.id AND pay.status = 'succeeded'
                LEFT JOIN beauty_promo_redemption used
                    ON used.appointment_id = a.id AND used.status IN ('reserved', 'redeemed')
                WHERE (CAST(:partner AS uuid) IS NULL OR a.partner_id = :partner)
                  AND (CAST(:city AS text) IS NULL OR a.city = :city)
                  AND (a.slot_start AT TIME ZONE p.timezone)::date BETWEEN :from AND :to
                  AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)
            )
            """;

    /** Payments by the salon-local date of their confirmation. */
    private static final String RECEIVED = """
            WITH received AS (
                SELECT a.partner_id, pay.amount_tenge, (pay.confirmed_at AT TIME ZONE p.timezone)::date AS day
                FROM appointment_payment pay
                JOIN appointment_request a ON a.id = pay.appointment_id
                JOIN partner p ON p.id = a.partner_id
                WHERE pay.status = 'succeeded'
                  AND (CAST(:partner AS uuid) IS NULL OR a.partner_id = :partner)
                  AND (CAST(:city AS text) IS NULL OR a.city = :city)
                  AND (pay.confirmed_at AT TIME ZONE p.timezone)::date BETWEEN :from AND :to
                  AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)
            )
            """;

    private final JdbcClient jdbc;

    private final Shards shards;

    ReportRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    private JdbcClient.StatementSpec query(String sql, UUID partnerId, String city, ReportPeriod period) {
        return jdbc.sql(sql).param("partner", partnerId).param("city", city)
                .param("from", period.from()).param("to", period.to())
                .param("elsewhere", shards.elsewhere());
    }

    public Map<String, Long> statusCounts(UUID partnerId, ReportPeriod period) {
        Map<String, Long> counts = new LinkedHashMap<>();
        query(VISITS + "SELECT status, count(*) AS total FROM visits GROUP BY status ORDER BY status", partnerId, null, period)
                .query((rs, i) -> counts.put(rs.getString("status"), rs.getLong("total")))
                .list();
        return counts;
    }

    public record Totals(long completedVisits, long completedValue, long unpaidVisits, long unpaidValue) {}

    public Totals totals(UUID partnerId, ReportPeriod period) {
        return query(VISITS + """
                SELECT count(*) AS completed, coalesce(sum(price_from_tenge), 0) AS value,
                       count(*) FILTER (WHERE paid IS NULL) AS unpaid,
                       coalesce(sum(price_from_tenge) FILTER (WHERE paid IS NULL), 0) AS unpaid_value
                FROM visits WHERE status = 'completed'
                """, partnerId, null, period)
                .query((rs, i) -> new Totals(rs.getLong("completed"), rs.getLong("value"), rs.getLong("unpaid"),
                        rs.getLong("unpaid_value")))
                .single();
    }

    public record Received(long payments, long amount) {}

    public Received received(UUID partnerId, ReportPeriod period) {
        return query(RECEIVED + "SELECT count(*) AS payments, coalesce(sum(amount_tenge), 0) AS amount FROM received",
                partnerId, null, period)
                .query((rs, i) -> new Received(rs.getLong("payments"), rs.getLong("amount")))
                .single();
    }

    public record Clients(long unique, long returning) {}

    /** Clients with a completed visit in the period; returning ones had an earlier one at the same salon. */
    public Clients clients(UUID partnerId, String city, ReportPeriod period) {
        return query(VISITS + """
                SELECT count(DISTINCT v.consumer_subject) AS unique_clients,
                       count(DISTINCT v.consumer_subject) FILTER (WHERE EXISTS (
                           SELECT 1 FROM appointment_request e
                           JOIN partner p ON p.id = e.partner_id
                           WHERE e.consumer_subject = v.consumer_subject AND e.partner_id = v.partner_id
                             AND e.status = 'completed'
                             AND (e.slot_start AT TIME ZONE p.timezone)::date < :from)) AS returning_clients
                FROM visits v WHERE v.status = 'completed'
                """, partnerId, city, period)
                .query((rs, i) -> new Clients(rs.getLong("unique_clients"), rs.getLong("returning_clients")))
                .single();
    }

    public record ClientSubject(String subject, boolean returning) {}

    /** The counted clients themselves, to count each once across shards. They never leave the service. */
    public List<ClientSubject> clientSubjects(String city, ReportPeriod period) {
        return query(VISITS + """
                SELECT v.consumer_subject, bool_or(EXISTS (
                           SELECT 1 FROM appointment_request e
                           JOIN partner p ON p.id = e.partner_id
                           WHERE e.consumer_subject = v.consumer_subject AND e.partner_id = v.partner_id
                             AND e.status = 'completed'
                             AND (e.slot_start AT TIME ZONE p.timezone)::date < :from)) AS came_back
                FROM visits v WHERE v.status = 'completed' AND v.consumer_subject IS NOT NULL
                GROUP BY v.consumer_subject
                """, null, city, period)
                .query((rs, i) -> new ClientSubject(rs.getString("consumer_subject"), rs.getBoolean("came_back")))
                .list();
    }

    public List<FinanceReport.Day> days(UUID partnerId, ReportPeriod period) {
        String visits = VISITS.strip().substring("WITH ".length());
        String received = RECEIVED.strip().substring("WITH ".length());
        return query("WITH " + visits + ", " + received + """
                , v AS (
                    SELECT day, count(*) AS appointments, count(*) FILTER (WHERE status = 'completed') AS completed,
                           coalesce(sum(price_from_tenge) FILTER (WHERE status = 'completed'), 0) AS value
                    FROM visits GROUP BY day
                ), r AS (SELECT day, sum(amount_tenge) AS amount FROM received GROUP BY day)
                SELECT coalesce(v.day, r.day) AS day, coalesce(v.appointments, 0) AS appointments,
                       coalesce(v.completed, 0) AS completed, coalesce(v.value, 0) AS value,
                       coalesce(r.amount, 0) AS amount
                FROM v FULL JOIN r ON r.day = v.day ORDER BY 1
                """, partnerId, null, period)
                .query((rs, i) -> new FinanceReport.Day(rs.getObject("day", LocalDate.class), rs.getLong("appointments"),
                        rs.getLong("completed"), rs.getLong("value"), rs.getLong("amount")))
                .list();
    }

    public List<FinanceReport.Specialist> specialists(UUID partnerId, ReportPeriod period) {
        return query(VISITS + """
                SELECT v.specialist_id, s.name, count(*) AS completed, sum(v.duration_minutes) AS minutes,
                       sum(v.price_from_tenge) AS value, coalesce(sum(v.paid), 0) AS paid
                FROM visits v LEFT JOIN specialist s ON s.id = v.specialist_id
                WHERE v.status = 'completed'
                GROUP BY v.specialist_id, s.name ORDER BY value DESC, s.name
                """, partnerId, null, period)
                .query((rs, i) -> new FinanceReport.Specialist(rs.getObject("specialist_id", UUID.class),
                        rs.getString("name"), rs.getLong("completed"), rs.getLong("minutes"), rs.getLong("value"),
                        rs.getLong("paid")))
                .list();
    }

    public List<FinanceReport.Service> services(UUID partnerId, ReportPeriod period) {
        return query(VISITS + """
                SELECT i.service_id, min(i.title_ru) AS title, count(*) AS completed, sum(i.price_from_tenge) AS value
                FROM visits v JOIN appointment_item i ON i.appointment_id = v.id
                WHERE v.status = 'completed'
                GROUP BY i.service_id ORDER BY value DESC, title
                """, partnerId, null, period)
                .query((rs, i) -> new FinanceReport.Service(rs.getObject("service_id", UUID.class),
                        rs.getString("title"), rs.getLong("completed"), rs.getLong("value")))
                .list();
    }

    public List<PlatformAnalytics.Day> platformDays(String city, ReportPeriod period) {
        String visits = VISITS.strip().substring("WITH ".length());
        String received = RECEIVED.strip().substring("WITH ".length());
        return query("WITH " + visits + ", " + received + """
                , v AS (
                    SELECT day, count(*) AS appointments, count(*) FILTER (WHERE status = 'completed') AS completed,
                           count(*) FILTER (WHERE status = 'cancelled') AS cancelled,
                           count(*) FILTER (WHERE status = 'declined') AS declined,
                           count(*) FILTER (WHERE status = 'no_show') AS no_show
                    FROM visits GROUP BY day
                ), r AS (SELECT day, sum(amount_tenge) AS amount FROM received GROUP BY day)
                SELECT coalesce(v.day, r.day) AS day, coalesce(v.appointments, 0) AS appointments,
                       coalesce(v.completed, 0) AS completed, coalesce(v.cancelled, 0) AS cancelled,
                       coalesce(v.declined, 0) AS declined, coalesce(v.no_show, 0) AS no_show,
                       coalesce(r.amount, 0) AS amount
                FROM v FULL JOIN r ON r.day = v.day ORDER BY 1
                """, null, city, period)
                .query((rs, i) -> new PlatformAnalytics.Day(rs.getObject("day", LocalDate.class),
                        rs.getLong("appointments"), rs.getLong("completed"), rs.getLong("cancelled"),
                        rs.getLong("declined"), rs.getLong("no_show"), rs.getLong("amount")))
                .list();
    }

    public List<PlatformAnalytics.Salon> topSalons(String city, ReportPeriod period, int limit) {
        String visits = VISITS.strip().substring("WITH ".length());
        String received = RECEIVED.strip().substring("WITH ".length());
        return query("WITH " + visits + ", " + received + """
                , v AS (
                    SELECT partner_id, count(*) AS appointments,
                           count(*) FILTER (WHERE status = 'completed') AS completed
                    FROM visits GROUP BY partner_id
                ), r AS (SELECT partner_id, sum(amount_tenge) AS amount FROM received GROUP BY partner_id)
                SELECT p.id, p.name, coalesce(v.appointments, 0) AS appointments,
                       coalesce(v.completed, 0) AS completed, coalesce(r.amount, 0) AS amount
                FROM v FULL JOIN r ON r.partner_id = v.partner_id
                JOIN partner p ON p.id = coalesce(v.partner_id, r.partner_id)
                ORDER BY completed DESC, appointments DESC, p.name, p.id LIMIT :limit
                """, null, city, period)
                .param("limit", limit)
                .query((rs, i) -> new PlatformAnalytics.Salon(rs.getObject("id", UUID.class), rs.getString("name"),
                        rs.getLong("appointments"), rs.getLong("completed"), rs.getLong("amount")))
                .list();
    }
}
