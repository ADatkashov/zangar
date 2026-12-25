package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.control.ListingModels.CampaignPage;
import com.zangar.homeservices.marketing.application.control.ListingModels.CampaignRow;
import com.zangar.homeservices.marketing.application.control.ListingModels.CampaignTotals;
import com.zangar.homeservices.marketing.application.control.ListingModels.MailingPage;
import com.zangar.homeservices.marketing.application.control.ListingModels.MailingRow;
import com.zangar.homeservices.marketing.application.control.ListingModels.MailingTotals;
import com.zangar.homeservices.marketing.application.control.ListingModels.Page;
import com.zangar.homeservices.marketing.application.control.ListingModels.PromoRow;

/**
 * Paged, filterable queries of the Control marketing screens. Every filter is a bound parameter; {@code q} is an already
 * escaped LIKE pattern and {@code lim}/{@code off} are already bounded.
 */
@Repository
public class MarketingListingRepository {
    private static final String PROMO_CTE = """
            WITH p AS (
                SELECT p.id, p.code, p.kind, p.value, p.audience_rule, p.service_code, p.min_order_tenge, p.total_limit, p.per_user_limit,
                       p.budget_tenge, p.spent_tenge, p.starts_at, p.ends_at, p.created_at,
                       (SELECT count(*) FROM mkt_promo_redemption r WHERE r.promo_id = p.id AND r.status IN ('reserved', 'redeemed')) AS used,
                       p.active
                FROM mkt_promo_code p),
            q AS (
                SELECT p.*, CASE WHEN NOT p.active THEN 'disabled'
                                 WHEN p.ends_at <= now() OR (p.total_limit IS NOT NULL AND p.used >= p.total_limit) THEN 'completed'
                                 WHEN p.starts_at > now() THEN 'scheduled' ELSE 'active' END AS st
                FROM p)
            """;

    private final JdbcClient jdbc;

    MarketingListingRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Page<PromoRow> promos(String status, String kind, String q, OffsetDateTime from, OffsetDateTime to, int off, int lim) {
        String where = " WHERE (CAST(:st AS text) IS NULL OR st = :st) AND (CAST(:kind AS text) IS NULL OR kind = :kind)"
                + " AND (CAST(:q AS text) IS NULL OR code ILIKE :q ESCAPE '\\')"
                + " AND (CAST(:f AS timestamptz) IS NULL OR ends_at > :f) AND (CAST(:t AS timestamptz) IS NULL OR starts_at < :t)";
        long total = jdbc.sql(PROMO_CTE + "SELECT count(*) FROM q" + where).param("st", status).param("kind", kind).param("q", q)
                .param("f", from).param("t", to).query(Long.class).single();
        List<PromoRow> rows = jdbc.sql(PROMO_CTE + """
                SELECT id, code, kind, value, audience_rule, service_code, min_order_tenge, total_limit, per_user_limit, used, budget_tenge,
                       spent_tenge, starts_at, ends_at, st FROM q""" + where + " ORDER BY created_at DESC, id LIMIT :lim OFFSET :off")
                .param("st", status).param("kind", kind).param("q", q).param("f", from).param("t", to).param("lim", lim).param("off", off)
                .query((rs, n) -> new PromoRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getLong(4), rs.getString(5),
                        rs.getString(6), rs.getLong(7), (Integer) rs.getObject(8), rs.getInt(9), rs.getLong(10), (Long) rs.getObject(11),
                        rs.getLong(12), rs.getObject(13, OffsetDateTime.class).toString(), rs.getObject(14, OffsetDateTime.class).toString(),
                        rs.getString(15))).list();
        Map<String, Long> counts = counts(PROMO_CTE + "SELECT st, count(*) FROM q GROUP BY st", List.of("active", "scheduled", "completed", "disabled"));
        return new Page<>(rows, total, counts, off, lim);
    }

    public CampaignPage campaigns(String status, String channel, String objective, String q, OffsetDateTime from, OffsetDateTime to, int off, int lim) {
        String where = " WHERE (CAST(:st AS text) IS NULL OR c.status = :st) AND (CAST(:ch AS text) IS NULL OR c.channel = :ch)"
                + " AND (CAST(:ob AS text) IS NULL OR c.objective = :ob) AND (CAST(:q AS text) IS NULL OR c.name ILIKE :q ESCAPE '\\')"
                + " AND (CAST(:f AS timestamptz) IS NULL OR c.ends_at IS NULL OR c.ends_at > :f)"
                + " AND (CAST(:t AS timestamptz) IS NULL OR c.starts_at IS NULL OR c.starts_at < :t)";
        long total = jdbc.sql("SELECT count(*) FROM mkt_campaign c" + where).param("st", status).param("ch", channel).param("ob", objective)
                .param("q", q).param("f", from).param("t", to).query(Long.class).single();
        List<CampaignRow> rows = jdbc.sql("""
                SELECT c.id, c.name, c.objective, c.channel, c.status, c.approval_status, c.starts_at, c.ends_at, c.budget_total_tenge,
                       (SELECT coalesce(sum(p.spent_tenge), 0) FROM mkt_promo_code p WHERE p.campaign_id = c.id),
                       (SELECT count(*) FROM mkt_event e WHERE e.campaign_id = c.id AND e.name IN ('campaign_viewed', 'push_opened', 'banner_clicked')),
                       (SELECT count(DISTINCT r.order_id) FROM mkt_promo_redemption r JOIN mkt_promo_code p ON p.id = r.promo_id
                        WHERE p.campaign_id = c.id AND r.status = 'redeemed')
                FROM mkt_campaign c""" + where + " ORDER BY c.created_at DESC, c.id LIMIT :lim OFFSET :off")
                .param("st", status).param("ch", channel).param("ob", objective).param("q", q).param("f", from).param("t", to)
                .param("lim", lim).param("off", off)
                .query((rs, n) -> new CampaignRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                        rs.getString(6), iso(rs.getObject(7, OffsetDateTime.class)), iso(rs.getObject(8, OffsetDateTime.class)), rs.getLong(9),
                        rs.getLong(10), rs.getLong(11), rs.getLong(12))).list();
        Map<String, Long> counts = counts("SELECT status, count(*) FROM mkt_campaign GROUP BY status",
                List.of("DRAFT", "SCHEDULED", "ACTIVE", "PAUSED", "COMPLETED", "ARCHIVED", "CANCELLED", "FAILED"));
        CampaignTotals totals = jdbc.sql("""
                SELECT coalesce(sum(budget_total_tenge), 0), (SELECT coalesce(sum(spent_tenge), 0) FROM mkt_promo_code WHERE campaign_id IS NOT NULL)
                FROM mkt_campaign WHERE status NOT IN ('CANCELLED', 'ARCHIVED')""")
                .query((rs, n) -> new CampaignTotals(rs.getLong(1), rs.getLong(2))).single();
        return new CampaignPage(new Page<>(rows, total, counts, off, lim), totals);
    }

    public MailingPage mailings(String channel, String status, String q, OffsetDateTime from, OffsetDateTime to, int off, int lim,
                                List<String> unavailable) {
        String where = " WHERE c.channel IN ('push', 'sms', 'email') AND (CAST(:ch AS text) IS NULL OR c.channel = :ch)"
                + " AND (CAST(:st AS text) IS NULL OR c.status = :st) AND (CAST(:q AS text) IS NULL OR c.name ILIKE :q ESCAPE '\\')"
                + " AND (CAST(:f AS timestamptz) IS NULL OR coalesce(c.starts_at, c.created_at) >= :f)"
                + " AND (CAST(:t AS timestamptz) IS NULL OR coalesce(c.starts_at, c.created_at) < :t)";
        long total = jdbc.sql("SELECT count(*) FROM mkt_campaign c" + where).param("ch", channel).param("st", status).param("q", q)
                .param("f", from).param("t", to).query(Long.class).single();
        List<MailingRow> rows = jdbc.sql("""
                SELECT c.id, c.name, c.channel, c.status, c.approval_status, c.starts_at,
                       (SELECT s.name FROM mkt_segment s WHERE c.audience ->> 'segmentId' = s.id::text),
                       (SELECT count(*) FROM mkt_push_send x WHERE x.campaign_id = c.id AND x.status = 'sent'),
                       (SELECT count(*) FROM mkt_push_send x WHERE x.campaign_id = c.id AND x.status = 'failed'),
                       (SELECT count(*) FROM mkt_push_send x WHERE x.campaign_id = c.id AND x.status = 'no_device'),
                       (SELECT count(*) FROM mkt_event e WHERE e.campaign_id = c.id AND e.name = 'push_opened')
                FROM mkt_campaign c""" + where + " ORDER BY coalesce(c.starts_at, c.created_at) DESC, c.id LIMIT :lim OFFSET :off")
                .param("ch", channel).param("st", status).param("q", q).param("f", from).param("t", to).param("lim", lim).param("off", off)
                .query((rs, n) -> new MailingRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                        iso(rs.getObject(6, OffsetDateTime.class)), rs.getString(7), rs.getLong(8), rs.getLong(9), rs.getLong(10), rs.getLong(11),
                        "push".equals(rs.getString(3)))).list();
        Map<String, Long> counts = counts("SELECT channel, count(*) FROM mkt_campaign WHERE channel IN ('push', 'sms', 'email') GROUP BY channel",
                List.of("push", "sms", "email"));
        MailingTotals totals = jdbc.sql("""
                SELECT (SELECT count(*) FROM mkt_push_send WHERE status = 'sent'), (SELECT count(*) FROM mkt_push_send WHERE status = 'failed'),
                       (SELECT count(*) FROM mkt_event WHERE name = 'push_opened' AND campaign_id IS NOT NULL)""")
                .query((rs, n) -> new MailingTotals(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(1) > 0 ? rs.getLong(3) * 10_000 / rs.getLong(1) : null)).single();
        return new MailingPage(new Page<>(rows, total, counts, off, lim), totals,
                unavailable);
    }

    private Map<String, Long> counts(String sql, List<String> keys) {
        Map<String, Long> out = new LinkedHashMap<>();
        keys.forEach(k -> out.put(k, 0L));
        jdbc.sql(sql).query((rs, n) -> out.put(rs.getString(1), rs.getLong(2))).list();
        return out;
    }

    private static String iso(OffsetDateTime t) {
        return t == null ? null : t.toString();
    }
}
