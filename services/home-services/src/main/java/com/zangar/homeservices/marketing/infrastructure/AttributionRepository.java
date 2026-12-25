package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.domain.AttributionRules.Row;

/** Attribution touches and their join with succeeded payments. */
@Repository
public class AttributionRepository {
    private final JdbcClient jdbc;

    AttributionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public long touchesInLastDay(String subject) {
        return jdbc.sql("SELECT count(*) FROM mkt_attribution_touch WHERE subject = :s AND touched_at > now() - interval '1 day'")
                .param("s", subject).query(Long.class).single();
    }

    public boolean touchedWithinHour(String subject, String source, String medium, UUID campaignId) {
        return jdbc.sql("""
                SELECT 1 FROM mkt_attribution_touch WHERE subject = :s AND source = :src AND medium = :med
                  AND campaign_id IS NOT DISTINCT FROM :c AND touched_at > now() - interval '1 hour'""")
                .param("s", subject).param("src", source).param("med", medium).param("c", campaignId).query(Integer.class).optional().isPresent();
    }

    public void insert(String subject, String source, String medium, UUID campaignId) {
        jdbc.sql("INSERT INTO mkt_attribution_touch (subject, source, medium, campaign_id) VALUES (:s, :src, :med, :c)")
                .param("s", subject).param("src", source).param("med", medium).param("c", campaignId).update();
    }

    /** {@code order} must be a fixed keyword (ASC or DESC) chosen by the caller, never user text. */
    public List<Row> touchedOrders(String order, OffsetDateTime from, OffsetDateTime to) {
        String sql = """
                WITH orders AS (
                    SELECT order_id, consumer_subject AS subject, created_at AS at, amount_tenge
                    FROM payment_intent WHERE status IN ('succeeded', 'partially_refunded') AND created_at >= :from AND created_at < :to),
                picked AS (
                    SELECT DISTINCT ON (o.order_id) o.order_id, o.subject, o.amount_tenge, t.source, t.medium, t.campaign_id
                    FROM orders o JOIN mkt_attribution_touch t ON t.subject = o.subject AND t.touched_at <= o.at
                    ORDER BY o.order_id, t.touched_at %s, t.id %s)
                SELECT source, medium, campaign_id, count(*), count(DISTINCT subject), coalesce(sum(amount_tenge), 0)
                FROM picked GROUP BY source, medium, campaign_id ORDER BY 6 DESC, source, medium""".formatted(order, order);
        return jdbc.sql(sql).param("from", from).param("to", to)
                .query((rs, n) -> new Row(rs.getString(1), rs.getString(2), rs.getObject(3, UUID.class), rs.getLong(4), rs.getLong(5), rs.getLong(6))).list();
    }

    public long paidOrders(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("SELECT count(*) FROM payment_intent WHERE status IN ('succeeded', 'partially_refunded') AND created_at >= :from AND created_at < :to")
                .param("from", from).param("to", to).query(Long.class).single();
    }

    public long paidRevenue(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM payment_intent WHERE status IN ('succeeded', 'partially_refunded') AND created_at >= :from AND created_at < :to")
                .param("from", from).param("to", to).query(Long.class).single();
    }
}
