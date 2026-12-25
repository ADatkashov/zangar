package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Marketing dashboard (slot 081). Every number is derived from stored first-party data: client banner events, paid orders
 * ({@code payment_intent}), promo redemptions and attribution touches. Nothing is invented; a number that cannot be
 * computed is listed in {@code unavailable}. "Marketing order" = a paid order with a redeemed/reserved promo or a prior
 * attribution touch of the same customer in the 30 days before the payment (last touch, best effort).
 */
@Service
public class MarketingDashboardService {
    public record Kpi(long value, long previous) {}

    public record Kpis(Kpi impressions, Kpi clicks, Kpi marketingOrders, Kpi promoUses, Long conversionBps, Long previousConversionBps) {}

    public record Point(String day, long impressions, long clicks, long orders) {}

    public record Source(String key, long orders) {}

    public record BannerRow(UUID id, String title, boolean hasImage, long impressions, long clicks, Long ctrBps) {}

    public record Activity(String at, String type, String title, String result) {}

    public record Dashboard(String from, String to, Kpis kpis, List<Point> series, List<Source> sources, List<BannerRow> banners,
                            List<Activity> activities, Map<String, String> definitions, List<MarketingOverviewService.Unavailable> unavailable) {}

    private static final String ATTRIBUTED_ORDERS = """
            WITH paid AS (
                SELECT p.order_id, p.consumer_subject, p.created_at FROM payment_intent p
                WHERE p.status IN ('succeeded', 'partially_refunded') AND p.created_at >= :f AND p.created_at < :t),
            tagged AS (
                SELECT o.order_id, o.created_at,
                       CASE WHEN EXISTS (SELECT 1 FROM mkt_promo_redemption r WHERE r.order_id = o.order_id AND r.status IN ('reserved', 'redeemed')) THEN 'promo'
                            ELSE (SELECT CASE WHEN t.campaign_id IS NOT NULL THEN 'campaign' ELSE 'other' END FROM mkt_attribution_touch t
                                  WHERE t.subject = o.consumer_subject AND t.touched_at <= o.created_at AND t.touched_at > o.created_at - interval '30 days'
                                  ORDER BY t.touched_at DESC, t.id DESC LIMIT 1) END AS source
                FROM paid o)
            """;

    private final JdbcClient jdbc;

    MarketingDashboardService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Dashboard dashboard(OffsetDateTime from, OffsetDateTime to) {
        if (!to.isAfter(from) || Duration.between(from, to).toDays() > 366) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The reporting period is invalid");
        }
        OffsetDateTime prevFrom = from.minus(Duration.between(from, to));
        long[] cur = totals(from, to);
        long[] prev = totals(prevFrom, from);
        Kpis kpis = new Kpis(new Kpi(cur[0], prev[0]), new Kpi(cur[1], prev[1]), new Kpi(cur[2], prev[2]), new Kpi(cur[3], prev[3]),
                bps(cur[2], cur[1]), bps(prev[2], prev[1]));
        return new Dashboard(from.toString(), to.toString(), kpis, series(from, to), sources(from, to), banners(from, to), activities(from, to),
                Map.of("marketingOrders", "Paid orders with a promo redemption or an attribution touch in the 30 days before payment (last touch)",
                        "conversion", "Marketing orders divided by banner clicks in the period",
                        "sources", "promo wins over campaign touch; other = touch without a campaign"),
                List.of(new MarketingOverviewService.Unavailable("bannerOrders", "Banner clicks are not linked to orders (no click-to-order attribution)"),
                        new MarketingOverviewService.Unavailable("adSpend", "No paid-ads spend ingestion; spend is limited to promo budgets")));
    }

    /** impressions, clicks, marketing orders, promo uses for the window. */
    private long[] totals(OffsetDateTime from, OffsetDateTime to) {
        long[] ev = jdbc.sql("""
                SELECT count(*) FILTER (WHERE name = 'banner_impression'), count(*) FILTER (WHERE name = 'banner_clicked')
                FROM mkt_event WHERE occurred_at >= :f AND occurred_at < :t AND name IN ('banner_impression', 'banner_clicked')""")
                .param("f", from).param("t", to).query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2)}).single();
        long orders = jdbc.sql(ATTRIBUTED_ORDERS + "SELECT count(*) FROM tagged WHERE source IS NOT NULL")
                .param("f", from).param("t", to).query(Long.class).single();
        long uses = jdbc.sql("SELECT count(*) FROM mkt_promo_redemption WHERE status = 'redeemed' AND updated_at >= :f AND updated_at < :t")
                .param("f", from).param("t", to).query(Long.class).single();
        return new long[] {ev[0], ev[1], orders, uses};
    }

    private static Long bps(long orders, long clicks) {
        return clicks > 0 ? orders * 10_000 / clicks : null;
    }

    private List<Point> series(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("""
                WITH days AS (SELECT d::date AS day FROM generate_series((CAST(:f AS timestamptz) AT TIME ZONE 'Asia/Almaty')::date, ((CAST(:t AS timestamptz) - interval '1 second') AT TIME ZONE 'Asia/Almaty')::date, interval '1 day') d),
                ev AS (SELECT (occurred_at AT TIME ZONE 'Asia/Almaty')::date AS day,
                              count(*) FILTER (WHERE name = 'banner_impression') AS imp, count(*) FILTER (WHERE name = 'banner_clicked') AS clk
                       FROM mkt_event WHERE occurred_at >= :f AND occurred_at < :t AND name IN ('banner_impression', 'banner_clicked') GROUP BY 1),
                ord AS (SELECT (p.created_at AT TIME ZONE 'Asia/Almaty')::date AS day, count(*) AS n FROM payment_intent p
                        WHERE p.status IN ('succeeded', 'partially_refunded') AND p.created_at >= :f AND p.created_at < :t
                          AND (EXISTS (SELECT 1 FROM mkt_promo_redemption r WHERE r.order_id = p.order_id AND r.status IN ('reserved', 'redeemed'))
                               OR EXISTS (SELECT 1 FROM mkt_attribution_touch a WHERE a.subject = p.consumer_subject AND a.touched_at <= p.created_at
                                          AND a.touched_at > p.created_at - interval '30 days'))
                        GROUP BY 1)
                SELECT days.day::text, coalesce(ev.imp, 0), coalesce(ev.clk, 0), coalesce(ord.n, 0)
                FROM days LEFT JOIN ev USING (day) LEFT JOIN ord USING (day) ORDER BY days.day LIMIT 400""")
                .param("f", from).param("t", to)
                .query((rs, n) -> new Point(rs.getString(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).list();
    }

    private List<Source> sources(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql(ATTRIBUTED_ORDERS + "SELECT source, count(*) FROM tagged WHERE source IS NOT NULL GROUP BY source ORDER BY 2 DESC, 1")
                .param("f", from).param("t", to).query((rs, n) -> new Source(rs.getString(1), rs.getLong(2))).list();
    }

    private List<BannerRow> banners(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("""
                SELECT b.id, b.title_ru, b.image_key IS NOT NULL,
                       count(e.id) FILTER (WHERE e.name = 'banner_impression'), count(e.id) FILTER (WHERE e.name = 'banner_clicked')
                FROM home_banner b
                LEFT JOIN mkt_event e ON e.props ->> 'banner' = b.id::text AND e.name IN ('banner_impression', 'banner_clicked')
                     AND e.occurred_at >= :f AND e.occurred_at < :t
                GROUP BY b.id, b.title_ru, b.image_key
                ORDER BY 5 DESC, 4 DESC, b.sort_order, b.id LIMIT 10""")
                .param("f", from).param("t", to)
                .query((rs, n) -> new BannerRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getBoolean(3), rs.getLong(4), rs.getLong(5),
                        rs.getLong(4) > 0 ? rs.getLong(5) * 10_000 / rs.getLong(4) : null)).list();
    }

    /** Latest real marketing changes: campaign lifecycle events, promo creation, banner creation. */
    private List<Activity> activities(OffsetDateTime from, OffsetDateTime to) {
        return jdbc.sql("""
                SELECT at, type, title, result FROM (
                    SELECT e.created_at AS at, 'campaign' AS type, c.name AS title, e.action AS result
                    FROM mkt_campaign_event e JOIN mkt_campaign c ON c.id = e.campaign_id
                    UNION ALL SELECT p.created_at, 'promo', p.code, CASE WHEN p.active THEN 'active' ELSE 'deactivated' END FROM mkt_promo_code p
                    UNION ALL SELECT b.created_at, 'banner', b.title_ru, CASE WHEN b.active THEN 'active' ELSE 'hidden' END FROM home_banner b
                ) x WHERE at >= :f AND at < :t ORDER BY at DESC LIMIT 10""")
                .param("f", from).param("t", to)
                .query((rs, n) -> new Activity(rs.getObject(1, OffsetDateTime.class).toString(), rs.getString(2), rs.getString(3), rs.getString(4))).list();
    }
}
