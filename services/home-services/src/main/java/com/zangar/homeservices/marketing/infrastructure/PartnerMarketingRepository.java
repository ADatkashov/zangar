package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** One company's order and customer-acquisition counts. Every read is bound to the caller's own partner id. */
@Repository
public class PartnerMarketingRepository {
    public record Orders(long created, long completed, long cancelled, long withPromo, long customers, long newCustomers,
                         long repeatCustomers) {}

    private final JdbcClient jdbc;

    PartnerMarketingRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /**
     * Orders created in the period. A customer is new when their first order with this company falls in the period, and
     * repeating when they have two or more orders with this company up to the period's end. Cancelled and declined orders
     * do not make a customer.
     */
    public Orders orders(UUID partnerId, OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("""
                WITH mine AS (SELECT b.id, b.consumer_subject AS s, b.status, b.created_at,
                                     b.status NOT IN ('cancelled', 'declined') AS live
                              FROM booking_request b WHERE b.partner_id = :p AND b.created_at < :t),
                c AS (SELECT s, min(created_at) FILTER (WHERE live) AS first_at, count(*) FILTER (WHERE live) AS n,
                             count(*) FILTER (WHERE live AND created_at >= :f) AS in_period
                      FROM mine GROUP BY s)
                SELECT count(*), count(*) FILTER (WHERE status = 'completed'), count(*) FILTER (WHERE NOT live),
                       count(*) FILTER (WHERE EXISTS (SELECT 1 FROM mkt_promo_redemption r WHERE r.order_id = mine.id
                                                      AND r.status IN ('reserved', 'redeemed'))),
                       (SELECT count(*) FROM c WHERE in_period > 0),
                       (SELECT count(*) FROM c WHERE in_period > 0 AND first_at >= :f),
                       (SELECT count(*) FROM c WHERE in_period > 0 AND n > 1)
                FROM mine WHERE created_at >= :f""")
                .param("p", partnerId).param("f", from).param("t", to)
                .query((rs, n) -> new Orders(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5), rs.getLong(6),
                        rs.getLong(7)))
                .single();
    }
}
