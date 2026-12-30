package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.marketing.application.CalendarModels.CalendarItem;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/**
 * Read-only union of campaigns, promo codes (personal codes excluded) and banners that have a publication window. A campaign
 * without any date is not on a calendar.
 */
@Repository
public class MarketingCalendarRepository {
    private static final String SQL = """
            WITH items AS (
                SELECT 'campaign' AS type, id, name AS title, starts_at, ends_at, status, channel
                FROM mkt_campaign WHERE starts_at IS NOT NULL OR ends_at IS NOT NULL
                UNION ALL
                SELECT 'promo_code', id, code, starts_at, ends_at,
                       CASE WHEN NOT active THEN 'deactivated' WHEN starts_at > now() THEN 'upcoming'
                            WHEN ends_at <= now() THEN 'ended' ELSE 'running' END, NULL
                FROM mkt_promo_code WHERE personal_subject IS NULL
                UNION ALL
                SELECT 'banner', b.id, b.title_ru, b.starts_at, b.ends_at,
                       CASE WHEN NOT b.active THEN 'hidden' WHEN b.starts_at > now() THEN 'upcoming'
                            WHEN b.ends_at <= now() THEN 'ended' WHEN c.id IS NOT NULL AND c.status <> 'ACTIVE' THEN 'waiting_campaign'
                            ELSE 'running' END, NULL
                FROM home_banner b LEFT JOIN mkt_campaign c ON c.id = b.campaign_id
                WHERE b.starts_at IS NOT NULL OR b.ends_at IS NOT NULL)
            SELECT type, id, title, starts_at, ends_at, status, channel FROM items
            WHERE (starts_at IS NULL OR starts_at < :to) AND (ends_at IS NULL OR ends_at > :from)
            ORDER BY starts_at NULLS FIRST, type, id LIMIT :limit""";

    private final JdbcClient jdbc;

    MarketingCalendarRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public List<CalendarItem> items(OffsetDateTime from, OffsetDateTime to, int limit) {
        return jdbc.sql(SQL).param("from", from).param("to", to).param("limit", limit)
                .query((rs, n) -> new CalendarItem(rs.getString(1), rs.getObject(2, UUID.class), rs.getString(3),
                        WireTime.isoOrNull(rs.getObject(4, OffsetDateTime.class)), WireTime.isoOrNull(rs.getObject(5, OffsetDateTime.class)),
                        rs.getString(6), rs.getString(7))).list();
    }
}
