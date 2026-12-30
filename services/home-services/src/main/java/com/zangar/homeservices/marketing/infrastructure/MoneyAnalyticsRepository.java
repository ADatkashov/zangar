package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * Read-only order value and recorded payments. {@code partnerId == null} is the whole platform (Control); otherwise the
 * query is restricted to that company's orders, so one company never sees another's figures.
 */
@Repository
public class MoneyAnalyticsRepository {
    /** Order value uses the promo rule: approved estimates, else a fixed price snapshot; otherwise unknown. */
    public record Value(long orders, long priced, long valueTenge, long customers) {}

    public record PaymentRow(String mode, long payments, long amountTenge, long refundedTenge, long commissionTenge, long customers) {}

    private final JdbcClient jdbc;

    MoneyAnalyticsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Orders created in the period that were not cancelled or declined; {@code completedOnly} keeps finished work. */
    public Value serviceValue(OffsetDateTime from, OffsetDateTime to, String city, UUID partnerId, boolean completedOnly) {
        return jdbc.sql("""
                SELECT count(*), count(v.amount), coalesce(sum(v.amount), 0), count(DISTINCT b.consumer_subject)
                FROM booking_request b
                CROSS JOIN LATERAL (SELECT coalesce((SELECT sum(e.amount_tenge) FROM estimate e WHERE e.booking_id = b.id AND e.status = 'approved'),
                                           CASE WHEN b.price_type = 'fixed' THEN b.price_from END) AS amount) v
                WHERE b.created_at >= :f AND b.created_at < :t AND b.status NOT IN ('cancelled', 'declined')
                  AND (NOT :done OR b.status = 'completed')
                  AND (CAST(:city AS text) IS NULL OR b.city_id = city_id_of(CAST(:city AS text)))
                  AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = CAST(:partner AS uuid))""")
                .param("f", from).param("t", to).param("city", city).param("partner", partnerId).param("done", completedOnly)
                .query((rs, n) -> new Value(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
    }

    /** Successful payments confirmed (direct) or settled (online) in the period, per mode plus a total row with mode {@code all}. */
    public List<PaymentRow> payments(OffsetDateTime from, OffsetDateTime to, String city, UUID partnerId) {
        return jdbc.sql("""
                SELECT coalesce(p.mode, 'all'), count(*), coalesce(sum(p.amount_tenge), 0), coalesce(sum(p.refunded_tenge), 0),
                       coalesce(sum(p.commission_tenge), 0), count(DISTINCT p.consumer_subject)
                FROM payment_intent p JOIN booking_request b ON b.id = p.order_id
                WHERE p.status IN ('succeeded', 'partially_refunded', 'refunded')
                  AND coalesce(p.confirmed_at, p.updated_at) >= :f AND coalesce(p.confirmed_at, p.updated_at) < :t
                  AND (CAST(:city AS text) IS NULL OR b.city_id = city_id_of(CAST(:city AS text)))
                  AND (CAST(:partner AS uuid) IS NULL OR b.partner_id = CAST(:partner AS uuid))
                GROUP BY GROUPING SETS ((p.mode), ()) ORDER BY 1""")
                .param("f", from).param("t", to).param("city", city).param("partner", partnerId)
                .query((rs, n) -> new PaymentRow(rs.getString(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5), rs.getLong(6))).list();
    }
}
