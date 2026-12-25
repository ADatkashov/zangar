package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Server-side paged, filterable read models for the Control marketing screens (slots 082, 085, 087). Pagination is
 * bounded (limit 1..100); every filter is a bound parameter; status counts ignore the search/period filters so the tab
 * badges stay stable, exactly like the reference.
 */
@Service
public class MarketingListingService {
    public record Page<T>(List<T> items, long total, Map<String, Long> counts, int offset, int limit) {}

    public record PromoRow(UUID id, String code, String kind, long value, String audienceRule, String serviceCode, long minOrderTenge,
                           Integer totalLimit, int perUserLimit, long used, Long budgetTenge, long spentTenge, String startsAt,
                           String endsAt, String status) {}

    public record CampaignRow(UUID id, String name, String objective, String channel, String status, String approvalStatus,
                              String startsAt, String endsAt, long budgetTotalTenge, long spentTenge, long views, long orders) {}

    public record CampaignTotals(long budgetTotalTenge, long spentTenge) {}

    public record CampaignPage(Page<CampaignRow> page, CampaignTotals totals) {}

    public record MailingRow(UUID id, String name, String channel, String status, String approvalStatus, String startsAt,
                             String audience, long sent, long failed, long noDevice, long opened, boolean deliverable) {}

    public record MailingTotals(long sent, long failed, long opened, Long openRateBps) {}

    public record MailingPage(Page<MailingRow> page, MailingTotals totals, List<String> unavailable) {}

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

    MarketingListingService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    static int boundedLimit(int limit) {
        return Math.min(Math.max(limit, 1), 100);
    }

    static int boundedOffset(int offset) {
        return Math.max(offset, 0);
    }

    /** Escapes LIKE wildcards so a search term is always a literal. */
    static String like(String q) {
        if (q == null || q.isBlank()) return null;
        String s = q.strip();
        if (s.length() > 80) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_query", "Search text is too long");
        return "%" + s.replace("\\", "\\\\").replace("%", "\\%").replace("_", "\\_") + "%";
    }

    private static void require(String value, String allowedRegex, String what) {
        if (value != null && !value.matches(allowedRegex)) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_" + what, "Unknown " + what);
    }

    // ---- promo codes (085) ---------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public Page<PromoRow> promos(String status, String kind, String q, OffsetDateTime from, OffsetDateTime to, int offset, int limit) {
        require(status, "active|scheduled|completed|disabled", "status");
        require(kind, "fixed|percent", "kind");
        int lim = boundedLimit(limit), off = boundedOffset(offset);
        String where = " WHERE (CAST(:st AS text) IS NULL OR st = :st) AND (CAST(:kind AS text) IS NULL OR kind = :kind)"
                + " AND (CAST(:q AS text) IS NULL OR code ILIKE :q ESCAPE '\\')"
                + " AND (CAST(:f AS timestamptz) IS NULL OR ends_at > :f) AND (CAST(:t AS timestamptz) IS NULL OR starts_at < :t)";
        long total = jdbc.sql(PROMO_CTE + "SELECT count(*) FROM q" + where).param("st", status).param("kind", kind).param("q", like(q))
                .param("f", from).param("t", to).query(Long.class).single();
        List<PromoRow> rows = jdbc.sql(PROMO_CTE + """
                SELECT id, code, kind, value, audience_rule, service_code, min_order_tenge, total_limit, per_user_limit, used, budget_tenge,
                       spent_tenge, starts_at, ends_at, st FROM q""" + where + " ORDER BY created_at DESC, id LIMIT :lim OFFSET :off")
                .param("st", status).param("kind", kind).param("q", like(q)).param("f", from).param("t", to).param("lim", lim).param("off", off)
                .query((rs, n) -> new PromoRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getLong(4), rs.getString(5),
                        rs.getString(6), rs.getLong(7), (Integer) rs.getObject(8), rs.getInt(9), rs.getLong(10), (Long) rs.getObject(11),
                        rs.getLong(12), rs.getObject(13, OffsetDateTime.class).toString(), rs.getObject(14, OffsetDateTime.class).toString(),
                        rs.getString(15))).list();
        Map<String, Long> counts = counts(PROMO_CTE + "SELECT st, count(*) FROM q GROUP BY st", List.of("active", "scheduled", "completed", "disabled"));
        return new Page<>(rows, total, counts, off, lim);
    }

    // ---- campaigns (082) -----------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public CampaignPage campaigns(String status, String channel, String objective, String q, OffsetDateTime from, OffsetDateTime to, int offset, int limit) {
        require(status, "DRAFT|SCHEDULED|ACTIVE|PAUSED|COMPLETED|ARCHIVED|CANCELLED|FAILED", "status");
        require(channel, "in_app_banner|push|sms|email|referral|google_ads|meta_ads|tiktok_ads|influencer|offline_qr|organic", "channel");
        require(objective, "acquisition|activation|retention|winback|awareness|slot_fill", "objective");
        int lim = boundedLimit(limit), off = boundedOffset(offset);
        String where = " WHERE (CAST(:st AS text) IS NULL OR c.status = :st) AND (CAST(:ch AS text) IS NULL OR c.channel = :ch)"
                + " AND (CAST(:ob AS text) IS NULL OR c.objective = :ob) AND (CAST(:q AS text) IS NULL OR c.name ILIKE :q ESCAPE '\\')"
                + " AND (CAST(:f AS timestamptz) IS NULL OR c.ends_at IS NULL OR c.ends_at > :f)"
                + " AND (CAST(:t AS timestamptz) IS NULL OR c.starts_at IS NULL OR c.starts_at < :t)";
        long total = jdbc.sql("SELECT count(*) FROM mkt_campaign c" + where).param("st", status).param("ch", channel).param("ob", objective)
                .param("q", like(q)).param("f", from).param("t", to).query(Long.class).single();
        List<CampaignRow> rows = jdbc.sql("""
                SELECT c.id, c.name, c.objective, c.channel, c.status, c.approval_status, c.starts_at, c.ends_at, c.budget_total_tenge,
                       (SELECT coalesce(sum(p.spent_tenge), 0) FROM mkt_promo_code p WHERE p.campaign_id = c.id),
                       (SELECT count(*) FROM mkt_event e WHERE e.campaign_id = c.id AND e.name IN ('campaign_viewed', 'push_opened', 'banner_clicked')),
                       (SELECT count(DISTINCT r.order_id) FROM mkt_promo_redemption r JOIN mkt_promo_code p ON p.id = r.promo_id
                        WHERE p.campaign_id = c.id AND r.status = 'redeemed')
                FROM mkt_campaign c""" + where + " ORDER BY c.created_at DESC, c.id LIMIT :lim OFFSET :off")
                .param("st", status).param("ch", channel).param("ob", objective).param("q", like(q)).param("f", from).param("t", to)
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

    // ---- mailings: push / email / sms campaigns (087) --------------------------------------------------------------------

    @Transactional(readOnly = true)
    public MailingPage mailings(String channel, String status, String q, OffsetDateTime from, OffsetDateTime to, int offset, int limit) {
        require(channel, "push|sms|email", "channel");
        require(status, "DRAFT|SCHEDULED|ACTIVE|PAUSED|COMPLETED|ARCHIVED|CANCELLED|FAILED", "status");
        int lim = boundedLimit(limit), off = boundedOffset(offset);
        String where = " WHERE c.channel IN ('push', 'sms', 'email') AND (CAST(:ch AS text) IS NULL OR c.channel = :ch)"
                + " AND (CAST(:st AS text) IS NULL OR c.status = :st) AND (CAST(:q AS text) IS NULL OR c.name ILIKE :q ESCAPE '\\')"
                + " AND (CAST(:f AS timestamptz) IS NULL OR coalesce(c.starts_at, c.created_at) >= :f)"
                + " AND (CAST(:t AS timestamptz) IS NULL OR coalesce(c.starts_at, c.created_at) < :t)";
        long total = jdbc.sql("SELECT count(*) FROM mkt_campaign c" + where).param("ch", channel).param("st", status).param("q", like(q))
                .param("f", from).param("t", to).query(Long.class).single();
        List<MailingRow> rows = jdbc.sql("""
                SELECT c.id, c.name, c.channel, c.status, c.approval_status, c.starts_at,
                       (SELECT s.name FROM mkt_segment s WHERE c.audience ->> 'segmentId' = s.id::text),
                       (SELECT count(*) FROM mkt_push_send x WHERE x.campaign_id = c.id AND x.status = 'sent'),
                       (SELECT count(*) FROM mkt_push_send x WHERE x.campaign_id = c.id AND x.status = 'failed'),
                       (SELECT count(*) FROM mkt_push_send x WHERE x.campaign_id = c.id AND x.status = 'no_device'),
                       (SELECT count(*) FROM mkt_event e WHERE e.campaign_id = c.id AND e.name = 'push_opened')
                FROM mkt_campaign c""" + where + " ORDER BY coalesce(c.starts_at, c.created_at) DESC, c.id LIMIT :lim OFFSET :off")
                .param("ch", channel).param("st", status).param("q", like(q)).param("f", from).param("t", to).param("lim", lim).param("off", off)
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
                List.of("delivered (the push provider only reports acceptance)", "email and sms delivery (no provider is connected)", "templates tab (texts live in the campaign creative)"));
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
