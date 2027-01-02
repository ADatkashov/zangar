package com.zangar.homeservices.marketing.infrastructure;

import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The marketing event log (mkt_event) and the narrow order read its backend emitters need. */
@Repository
public class MarketingEventRepository {
    private final JdbcClient jdbc;

    MarketingEventRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Returns false for a duplicate (name, dedupe key). */
    public boolean insert(String name, int version, String dedupeKey, String subjectHash, String service, String city, UUID campaignId,
                          String propsJson) {
        return jdbc.sql("""
                INSERT INTO mkt_event (name, schema_version, dedupe_key, subject_hash, service, city, campaign_id, props)
                VALUES (:n, :v, :d, :s, :svc, :city, :c, CAST(:p AS jsonb))
                ON CONFLICT (name, dedupe_key) DO NOTHING
                """).param("n", name).param("v", version).param("d", dedupeKey)
                .param("s", subjectHash).param("svc", service).param("city", city)
                .param("c", campaignId).param("p", propsJson).update() == 1;
    }

    /** What a backend emitter may know about an order: hashed by the caller, never a name, phone or address. */
    public record OrderFacts(String consumer, UUID offerId, String city, String status, long paidTenge) {}

    public java.util.Optional<OrderFacts> orderFacts(UUID orderId) {
        return jdbc.sql("""
                SELECT b.consumer_subject, b.offer_id, o.city, b.status,
                       (SELECT coalesce(sum(p.amount_tenge), 0) FROM payment_intent p
                        WHERE p.order_id = b.id AND p.status IN ('succeeded', 'partially_refunded', 'refunded'))
                FROM booking_request b JOIN service_offer o ON o.id = b.offer_id WHERE b.id = :id""").param("id", orderId)
                .query((rs, n) -> new OrderFacts(rs.getString(1), rs.getObject(2, UUID.class), rs.getString(3), rs.getString(4), rs.getLong(5)))
                .optional();
    }

    public long recentCount(String name, String subjectHash, int minutes) {
        return jdbc.sql("SELECT count(*) FROM mkt_event WHERE name = :n AND subject_hash = :s AND occurred_at > current_timestamp - make_interval(mins => :m)")
                .param("n", name).param("s", subjectHash).param("m", minutes).query(Long.class).single();
    }
}
