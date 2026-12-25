package com.zangar.homeservices.marketing.application;

import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;

/**
 * Marketing dashboard numbers. Only values that can be derived from real stored data are returned; a metric the platform
 * cannot yet compute is listed under {@code unavailable} with the reason, never invented (CAC, ROAS, LTV need ad-spend
 * ingestion or attribution that does not exist yet).
 */
@Service
public class MarketingOverviewService {
    public record Unavailable(String metric, String reason) {}

    public record Overview(String from, String to, Map<String, Long> campaignsByStatus, long promoRedemptions,
                           long promoDiscountTenge, long platformFundedTenge, long partnerFundedTenge,
                           Map<String, Long> events, Long bannerCtrBps, boolean hasData, List<Unavailable> unavailable) {}

    private final JdbcClient jdbc;

    MarketingOverviewService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Overview overview(OffsetDateTime from, OffsetDateTime to) {
        Map<String, Long> byStatus = new LinkedHashMap<>();
        jdbc.sql("SELECT status, count(*) FROM mkt_campaign GROUP BY status ORDER BY status")
                .query((rs, n) -> byStatus.put(rs.getString(1), rs.getLong(2))).list();
        var promo = jdbc.sql("""
                SELECT count(*), coalesce(sum(discount_tenge), 0), coalesce(sum(platform_funded_tenge), 0), coalesce(sum(partner_funded_tenge), 0)
                FROM mkt_promo_redemption WHERE status = 'redeemed' AND updated_at >= :f AND updated_at < :t""")
                .param("f", from).param("t", to)
                .query((rs, n) -> new long[] {rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4)}).single();
        Map<String, Long> events = new LinkedHashMap<>();
        jdbc.sql("SELECT name, count(*) FROM mkt_event WHERE occurred_at >= :f AND occurred_at < :t GROUP BY name ORDER BY name")
                .param("f", from).param("t", to).query((rs, n) -> events.put(rs.getString(1), rs.getLong(2))).list();
        long imp = events.getOrDefault("banner_impression", 0L);
        long clk = events.getOrDefault("banner_clicked", 0L);
        Long ctr = imp > 0 ? clk * 10_000 / imp : null;
        boolean hasData = !byStatus.isEmpty() || promo[0] > 0 || !events.isEmpty();
        List<Unavailable> unavailable = List.of(
                new Unavailable("cac", "Needs ad-spend ingestion and attribution (not built yet)"),
                new Unavailable("cpa", "Needs ad-spend ingestion (not built yet)"),
                new Unavailable("cpi", "Needs an install-attribution provider (not configured)"),
                new Unavailable("roas", "Needs ad-spend ingestion (not built yet)"),
                new Unavailable("ltv", "Needs cohort history; too little data"),
                new Unavailable("retention", "Needs cohort history; too little data"),
                new Unavailable("churn", "Needs cohort history; too little data"));
        return new Overview(from.toString(), to.toString(), byStatus, promo[0], promo[1], promo[2], promo[3], events, ctr, hasData, unavailable);
    }
}
