package com.zangar.homeservices.partners.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.partners.application.PartnerDtos.*;
import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class PartnerStatsRepository {
    private final JdbcClient jdbc;

    public PartnerStatsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Order counters of one offer of [partnerId]; empty when the offer is not theirs. */
    public Optional<ServiceStatsView> serviceStats(UUID partnerId, UUID offerId) {
        boolean own = jdbc.sql("SELECT EXISTS (SELECT 1 FROM service_offer WHERE id = :o AND partner_id = :p)")
                .param("o", offerId).param("p", partnerId).query(Boolean.class).single();
        if (!own) return Optional.empty();
        return jdbc.sql("""
                        SELECT count(*),
                               count(*) FILTER (WHERE status = 'completed'),
                               count(*) FILTER (WHERE status IN ('pending','confirmed','assigned','accepted','en_route','arrived','in_progress')),
                               count(*) FILTER (WHERE status = 'cancelled'),
                               count(*) FILTER (WHERE status = 'declined')
                        FROM booking_request WHERE offer_id = :o""")
                .param("o", offerId)
                .query((rs, n) -> new ServiceStatsView(offerId, rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5)))
                .optional();
    }

    public TeamStatsView teamStats(UUID partner, java.time.LocalDate start, java.time.LocalDate endExclusive) {
        OffsetDateTime from = start.atStartOfDay(WireTime.ZONE).toOffsetDateTime();
        OffsetDateTime to = endExclusive.atStartOfDay(WireTime.ZONE).toOffsetDateTime();
        record Member(TeamEmployee employee, boolean active, boolean busy, long points) {}
        // A review has no publication timestamp. Use creation time and current publication status.
        List<Member> members = jdbc.sql("""
                SELECT s.id, s.active,
                       bool_or(b.status IN ('assigned','accepted','en_route','arrived','in_progress')) AS busy,
                       count(b.id) FILTER (WHERE b.status = 'completed' AND b.slot_start >= :lo AND b.slot_start < :hi),
                       round(avg(r.rating), 1), count(r.id), coalesce(sum(r.rating), 0)
                FROM specialist s
                LEFT JOIN booking_request b ON b.specialist_id = s.id AND b.partner_id = s.partner_id
                LEFT JOIN review r ON r.booking_id = b.id AND b.status = 'completed' AND r.published
                                  AND r.created_at >= :lo AND r.created_at < :hi
                WHERE s.partner_id = :p
                GROUP BY s.id ORDER BY s.id
                """).param("p", partner).param("lo", from).param("hi", to)
                .query((rs, n) -> new Member(new TeamEmployee(rs.getObject(1, UUID.class), rs.getLong(4),
                        rs.getBigDecimal(5), rs.getLong(6)), rs.getBoolean(2), rs.getBoolean(3), rs.getLong(7))).list();
        record Day(java.time.LocalDate date, long count) {}
        List<Day> days = jdbc.sql("""
                SELECT (slot_start AT TIME ZONE 'Asia/Almaty')::date, count(*)
                FROM booking_request WHERE partner_id = :p AND status = 'completed'
                  AND slot_start >= :lo AND slot_start < :hi GROUP BY 1
                """).param("p", partner).param("lo", from).param("hi", to)
                .query((rs, n) -> new Day(rs.getObject(1, java.time.LocalDate.class), rs.getLong(2))).list();
        List<Long> counts = new java.util.ArrayList<>(java.util.Collections.nCopies(
                (int) (endExclusive.toEpochDay() - start.toEpochDay()), 0L));
        for (Day day : days) counts.set((int) (day.date().toEpochDay() - start.toEpochDay()), day.count());
        // Settlement legs of online payments, plus what the company confirmed it received directly, net of returns.
        long revenue = jdbc.sql("""
                SELECT (SELECT coalesce(sum(CASE kind WHEN 'partner_payable' THEN amount_tenge
                                                      WHEN 'partner_clawback' THEN -amount_tenge END), 0)
                          FROM payment_settlement WHERE partner_id = :p AND created_at >= :lo AND created_at < :hi)
                     + (SELECT coalesce(sum(amount_tenge - refunded_tenge), 0)
                          FROM payment_intent WHERE settlement_partner_id = :p AND mode = 'direct'
                            AND status IN ('succeeded', 'partially_refunded', 'refunded')
                            AND confirmed_at >= :lo AND confirmed_at < :hi)
                """).param("p", partner).param("lo", from).param("hi", to).query(Long.class).single();
        int active = 0, busy = 0;
        long points = 0, published = 0;
        for (Member member : members) {
            if (member.active()) {
                active++;
                if (member.busy()) busy++;
            }
            points += member.points();
            published += member.employee().published();
        }
        BigDecimal rating = published == 0 ? null : BigDecimal.valueOf(points)
                .divide(BigDecimal.valueOf(published), 1, java.math.RoundingMode.HALF_UP);
        return new TeamStatsView(active, counts.stream().mapToLong(Long::longValue).sum(), revenue, rating,
                counts, members.stream().map(Member::employee).toList(), busy, active - busy, members.size() - active);
    }

    /**
     * Aggregates of one specialist of [partnerId]; empty when the specialist is not theirs.
     * Published-rating semantics mirror the public aggregates: Control-published reviews on completed jobs.
     */
    public Optional<SpecialistStatsView> specialistStats(UUID partnerId, UUID specialistId) {
        boolean own = jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :s AND partner_id = :p)")
                .param("s", specialistId).param("p", partnerId).query(Boolean.class).single();
        if (!own) return Optional.empty();
        return jdbc.sql("""
                        SELECT
                          (SELECT count(*) FROM booking_request WHERE specialist_id = :s AND status = 'completed'),
                          (SELECT count(*) FROM booking_request WHERE specialist_id = :s
                             AND status IN ('assigned','accepted','en_route','arrived','in_progress')),
                          (SELECT count(*) FROM review r JOIN booking_request b ON b.id = r.booking_id
                             WHERE b.specialist_id = :s AND b.status = 'completed' AND r.published),
                          (SELECT round(avg(r.rating), 1) FROM review r JOIN booking_request b ON b.id = r.booking_id
                             WHERE b.specialist_id = :s AND b.status = 'completed' AND r.published)""")
                .param("s", specialistId)
                .query((rs, n) -> new SpecialistStatsView(specialistId, rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getObject(4, java.math.BigDecimal.class)))
                .optional();
    }
}
