package com.zangar.beauty.oversight.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.appointment.domain.AppointmentLifecycle;
import com.zangar.beauty.oversight.domain.ControlPartner;
import com.zangar.beauty.oversight.domain.ControlService;
import com.zangar.beauty.oversight.domain.ControlSpecialist;
import com.zangar.beauty.oversight.domain.ControlWorkingDay;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read-only Control directory and dashboard queries. */
@Repository
public class OversightRepository {
    private static final String PARTNERS = """
            SELECT p.id, p.name, p.city, p.address_text, p.timezone, p.active, p.suspended_at, p.suspension_reason,
                   p.created_at,
                   (SELECT count(*) FROM specialist s WHERE s.partner_id = p.id AND s.active) AS specialists,
                   (SELECT count(*) FROM service_offer o WHERE o.partner_id = p.id AND o.active) AS services
            FROM partner p
            """;
    private static final String PARTNER_WHERE = """
            WHERE (CAST(:city AS text) IS NULL OR p.city = :city)
              AND (CAST(:suspended AS boolean) IS NULL OR (p.suspended_at IS NOT NULL) = :suspended)
              AND (:query = '' OR strpos(lower(p.name), lower(:query)) > 0)
              AND NOT coalesce(p.city_id = ANY(CAST(:elsewhere AS uuid[])), false)
            """;

    private final Shards shards;
    private final JdbcClient jdbc;

    OversightRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    public long countPartners(String city, Boolean suspended, String query) {
        return jdbc.sql("SELECT count(*) FROM partner p " + PARTNER_WHERE)
                .param("elsewhere", shards.elsewhere())
                .param("city", city).param("suspended", suspended).param("query", query)
                .query(Long.class).single();
    }

    public List<ControlPartner> partners(String city, Boolean suspended, String query, int limit, long offset) {
        return jdbc.sql(PARTNERS + PARTNER_WHERE + "ORDER BY p.name, p.id LIMIT :limit OFFSET :offset")
                .param("elsewhere", shards.elsewhere())
                .param("city", city).param("suspended", suspended).param("query", query)
                .param("limit", limit).param("offset", offset)
                .query((rs, i) -> partner(rs)).list();
    }

    public Optional<ControlPartner> partner(UUID id) {
        return jdbc.sql(PARTNERS + "WHERE p.id = :id").param("id", id).query((rs, i) -> partner(rs)).optional();
    }

    public int memberCount(UUID partnerId) {
        return jdbc.sql("SELECT count(*) FROM partner_member WHERE partner_id = :id")
                .param("id", partnerId).query(Integer.class).single();
    }

    public List<ControlWorkingDay> schedule(UUID partnerId) {
        return jdbc.sql("SELECT weekday, start_time, end_time FROM partner_schedule WHERE partner_id = :id ORDER BY weekday")
                .param("id", partnerId)
                .query((rs, i) -> new ControlWorkingDay(rs.getInt("weekday"),
                        rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime()))
                .list();
    }

    public List<ControlSpecialist> specialists(UUID partnerId) {
        return jdbc.sql("""
                        SELECT id, partner_id, name, active, available, subject IS NOT NULL AS linked, restricted,
                               restricted_at, restriction_reason
                        FROM specialist WHERE partner_id = :id ORDER BY name, id
                        """)
                .param("id", partnerId)
                .query((rs, i) -> new ControlSpecialist(rs.getObject("id", UUID.class),
                        rs.getObject("partner_id", UUID.class), rs.getString("name"), rs.getBoolean("active"),
                        rs.getBoolean("available"), rs.getBoolean("linked"), rs.getBoolean("restricted"),
                        rs.getObject("restricted_at", OffsetDateTime.class), rs.getString("restriction_reason")))
                .list();
    }

    public List<ControlService> services(UUID partnerId) {
        return jdbc.sql("""
                        SELECT o.id, o.partner_id, o.title_ru, c.code, o.price_type, o.price_from_tenge, o.currency,
                               o.duration_minutes, o.active, o.suspended_at, o.suspension_reason
                        FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.partner_id = :id ORDER BY o.title_ru, o.id
                        """)
                .param("id", partnerId)
                .query((rs, i) -> {
                    OffsetDateTime suspendedAt = rs.getObject("suspended_at", OffsetDateTime.class);
                    return new ControlService(rs.getObject("id", UUID.class), rs.getObject("partner_id", UUID.class),
                            rs.getString("title_ru"), rs.getString("code"), rs.getString("price_type"),
                            rs.getInt("price_from_tenge"), rs.getString("currency").trim(), rs.getInt("duration_minutes"),
                            rs.getBoolean("active"), suspendedAt != null, suspendedAt, rs.getString("suspension_reason"));
                })
                .list();
    }

    public Map<String, Long> statusCounts(UUID partnerId) {
        Map<String, Long> counts = zeroCounts();
        jdbc.sql("SELECT status, count(*) AS total FROM appointment_request WHERE partner_id = :id GROUP BY status")
                .param("id", partnerId)
                .query((rs, i) -> counts.put(rs.getString("status"), rs.getLong("total")))
                .list();
        return counts;
    }

    public Map<String, Long> statusCounts(LocalDate from, LocalDate to, String city) {
        Map<String, Long> counts = zeroCounts();
        jdbc.sql("""
                        SELECT a.status, count(*) AS total
                        FROM appointment_request a JOIN partner p ON p.id = a.partner_id
                        WHERE (CAST(:city AS text) IS NULL OR a.city = :city)
                          AND (a.slot_start AT TIME ZONE p.timezone)::date BETWEEN :from AND :to
                          AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)
                        GROUP BY a.status
                        """)
                .param("elsewhere", shards.elsewhere())
                .param("city", city).param("from", from).param("to", to)
                .query((rs, i) -> counts.put(rs.getString("status"), rs.getLong("total")))
                .list();
        return counts;
    }

    public record Money(long payments, long amountTenge) {}

    public Money confirmedPayments(LocalDate from, LocalDate to, String city) {
        return jdbc.sql("""
                        SELECT count(*) AS payments, coalesce(sum(pay.amount_tenge), 0) AS amount
                        FROM appointment_payment pay
                        JOIN appointment_request a ON a.id = pay.appointment_id
                        JOIN partner p ON p.id = a.partner_id
                        WHERE pay.status = 'succeeded' AND (CAST(:city AS text) IS NULL OR a.city = :city)
                          AND (pay.confirmed_at AT TIME ZONE p.timezone)::date BETWEEN :from AND :to
                          AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)
                        """)
                .param("elsewhere", shards.elsewhere())
                .param("city", city).param("from", from).param("to", to)
                .query((rs, i) -> new Money(rs.getLong("payments"), rs.getLong("amount")))
                .single();
    }

    public record Directory(long partners, long suspendedPartners, long specialists, long suspendedSpecialists,
                            long services, long suspendedServices, long unpublishedReviews) {}

    /** Current totals; not limited to the period. */
    public Directory directory(String city) {
        return jdbc.sql("""
                        WITH salons AS (
                          SELECT id, suspended_at FROM partner WHERE (CAST(:city AS text) IS NULL OR city = :city)
                            AND NOT coalesce(city_id = ANY(CAST(:elsewhere AS uuid[])), false)
                        )
                        SELECT
                          (SELECT count(*) FROM salons) AS partners,
                          (SELECT count(*) FROM salons WHERE suspended_at IS NOT NULL) AS suspended_partners,
                          (SELECT count(*) FROM specialist s JOIN salons p ON p.id = s.partner_id WHERE s.active) AS specialists,
                          (SELECT count(*) FROM specialist s JOIN salons p ON p.id = s.partner_id
                             WHERE s.active AND s.restricted) AS suspended_specialists,
                          (SELECT count(*) FROM service_offer o JOIN salons p ON p.id = o.partner_id WHERE o.active) AS services,
                          (SELECT count(*) FROM service_offer o JOIN salons p ON p.id = o.partner_id
                             WHERE o.active AND o.suspended_at IS NOT NULL) AS suspended_services,
                          (SELECT count(*) FROM review r JOIN appointment_request a ON a.id = r.appointment_id
                             JOIN salons p ON p.id = a.partner_id WHERE NOT r.published) AS unpublished_reviews
                        """)
                .param("elsewhere", shards.elsewhere())
                .param("city", city)
                .query((rs, i) -> new Directory(rs.getLong("partners"), rs.getLong("suspended_partners"),
                        rs.getLong("specialists"), rs.getLong("suspended_specialists"), rs.getLong("services"),
                        rs.getLong("suspended_services"), rs.getLong("unpublished_reviews")))
                .single();
    }

    public record Rating(BigDecimal average, int count) {}

    /** Published reviews only, like the public salon page. */
    public Rating rating(UUID partnerId) {
        return jdbc.sql("""
                        SELECT round(avg(r.rating), 2) AS average, count(*) AS total
                        FROM review r JOIN appointment_request a ON a.id = r.appointment_id
                        WHERE a.partner_id = :id AND r.published
                        """)
                .param("id", partnerId)
                .query((rs, i) -> new Rating(rs.getBigDecimal("average"), rs.getInt("total")))
                .single();
    }

    private static Map<String, Long> zeroCounts() {
        Map<String, Long> counts = new LinkedHashMap<>();
        AppointmentLifecycle.statuses().stream().sorted().forEach(status -> counts.put(status, 0L));
        return counts;
    }

    private static ControlPartner partner(ResultSet rs) throws SQLException {
        OffsetDateTime suspendedAt = rs.getObject("suspended_at", OffsetDateTime.class);
        return new ControlPartner(rs.getObject("id", UUID.class), rs.getString("name"), rs.getString("city"),
                rs.getString("address_text"), rs.getString("timezone"), rs.getBoolean("active"), suspendedAt != null,
                suspendedAt, rs.getString("suspension_reason"), rs.getInt("specialists"), rs.getInt("services"),
                rs.getObject("created_at", OffsetDateTime.class));
    }
}
