package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * First-party, best-effort attribution. A touch is recorded when the customer arrives through a tracked link or campaign;
 * the first/last-touch models are computed on read over succeeded payments. Without ad-spend data there is no CAC or ROAS here,
 * and groups smaller than {@link #DEFAULT_MIN_GROUP} customers are merged so a row cannot identify a person.
 */
@Service
public class AttributionService {
    static final int DEFAULT_MIN_GROUP = 5;
    static final int MAX_TOUCHES_PER_DAY = 20;
    private static final Pattern TOKEN = Pattern.compile("^[a-z0-9][a-z0-9_-]{0,39}$");

    public record Row(String source, String medium, UUID campaignId, long orders, long customers, long revenueTenge) {}

    public record Summary(String model, String from, String to, List<Row> rows, long unattributedOrders, long totalOrders,
                          long totalRevenueTenge, String note) {}

    private final JdbcClient jdbc;

    private final int minGroup;

    AttributionService(JdbcClient jdbc, @org.springframework.beans.factory.annotation.Value("${zangar.marketing.attribution-min-group:5}") int minGroup) {
        this.jdbc = jdbc;
        this.minGroup = Math.max(1, minGroup);
    }

    /** Returns false when the touch was a duplicate within the hour or over the daily limit (silently ignored, never an error for the app). */
    @Transactional
    public boolean touch(String subject, String source, String medium, UUID campaignId) {
        String src = normalize(source, null);
        String med = normalize(medium, "none");
        if (src == null || med == null) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_attribution", "source and medium are lowercase tokens up to 40 characters");
        if (campaignId != null && jdbc.sql("SELECT 1 FROM mkt_campaign WHERE id = :id").param("id", campaignId).query(Integer.class).optional().isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_attribution", "Unknown campaign");
        }
        long today = jdbc.sql("SELECT count(*) FROM mkt_attribution_touch WHERE subject = :s AND touched_at > now() - interval '1 day'")
                .param("s", subject).query(Long.class).single();
        if (today >= MAX_TOUCHES_PER_DAY) return false;
        boolean dup = jdbc.sql("""
                SELECT 1 FROM mkt_attribution_touch WHERE subject = :s AND source = :src AND medium = :med
                  AND campaign_id IS NOT DISTINCT FROM :c AND touched_at > now() - interval '1 hour'""")
                .param("s", subject).param("src", src).param("med", med).param("c", campaignId).query(Integer.class).optional().isPresent();
        if (dup) return false;
        jdbc.sql("INSERT INTO mkt_attribution_touch (subject, source, medium, campaign_id) VALUES (:s, :src, :med, :c)")
                .param("s", subject).param("src", src).param("med", med).param("c", campaignId).update();
        return true;
    }

    @Transactional(readOnly = true)
    public Summary summary(String model, OffsetDateTime from, OffsetDateTime to) {
        String order = switch (model) {
            case "first_touch" -> "ASC";
            case "last_touch" -> "DESC";
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "model must be first_touch or last_touch");
        };
        if (!to.isAfter(from) || from.plusDays(366).isBefore(to)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Period must be positive and at most 366 days");
        }
        // order is a fixed keyword chosen above, never user text.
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
        List<Row> raw = jdbc.sql(sql).param("from", from).param("to", to)
                .query((rs, n) -> new Row(rs.getString(1), rs.getString(2), rs.getObject(3, UUID.class), rs.getLong(4), rs.getLong(5), rs.getLong(6))).list();
        long totalOrders = jdbc.sql("SELECT count(*) FROM payment_intent WHERE status IN ('succeeded', 'partially_refunded') AND created_at >= :from AND created_at < :to")
                .param("from", from).param("to", to).query(Long.class).single();
        long totalRevenue = jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM payment_intent WHERE status IN ('succeeded', 'partially_refunded') AND created_at >= :from AND created_at < :to")
                .param("from", from).param("to", to).query(Long.class).single();
        List<Row> rows = new ArrayList<>();
        long smallOrders = 0, smallCustomers = 0, smallRevenue = 0, attributed = 0;
        for (Row r : raw) {
            attributed += r.orders();
            if (r.customers() < minGroup) {
                smallOrders += r.orders(); smallCustomers += r.customers(); smallRevenue += r.revenueTenge();
            } else {
                rows.add(r);
            }
        }
        if (smallOrders > 0) rows.add(new Row("(small groups)", "none", null, smallOrders, smallCustomers, smallRevenue));
        return new Summary(model, from.toString(), to.toString(), rows, totalOrders - attributed, totalOrders, totalRevenue,
                "Best-effort, first-party only; no ad-spend data, so no CAC or ROAS. Groups under " + minGroup + " customers are merged.");
    }

    private static String normalize(String v, String fallback) {
        if (v == null || v.isBlank()) return fallback;
        String s = v.strip().toLowerCase(java.util.Locale.ROOT);
        return TOKEN.matcher(s).matches() ? s : null;
    }
}
