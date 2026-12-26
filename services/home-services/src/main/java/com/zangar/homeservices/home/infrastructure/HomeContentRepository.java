package com.zangar.homeservices.home.infrastructure;

import com.zangar.homeservices.home.application.HomeRows.*;
import com.zangar.homeservices.home.application.HomeViews.*;
import com.zangar.homeservices.home.domain.HomeRules;
import com.zangar.homeservices.home.domain.HomeSectionKey;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The Home reads that are the same for everyone in a city. */
@Repository
public class HomeContentRepository {
    private final JdbcClient jdbc;

    HomeContentRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean cityActive(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :c AND active)").param("c", slug).query(Boolean.class).single();
    }

    public Optional<City> city(String slug, String l) {
        return jdbc.sql("SELECT slug, name_" + l + " FROM city WHERE slug = :c").param("c", slug)
                .query((rs, i) -> new City(rs.getString(1), rs.getString(2))).optional();
    }

    /** The enabled blocks published now, in order. A city with its own layout replaces the common one entirely. */
    public Layout layout(String city) {
        List<Section> sections = new ArrayList<>();
        Map<String, Integer> limits = new LinkedHashMap<>();
        jdbc.sql("""
                SELECT section_key, item_limit FROM home_section
                WHERE coalesce(city, '') = CASE WHEN EXISTS (SELECT 1 FROM home_section WHERE city = :c) THEN :c ELSE '' END
                  AND enabled AND (starts_at IS NULL OR starts_at <= current_timestamp) AND (ends_at IS NULL OR ends_at > current_timestamp)
                ORDER BY position, section_key""")
                .param("c", city).query((rs, i) -> {
                    HomeSectionKey.of(rs.getString(1)).ifPresent(k -> limits.put(k.code(), limit(rs, k)));
                    return null;
                }).list();
        limits.forEach((key, limit) -> sections.add(new Section(key, limit, null)));
        return new Layout(sections, limits);
    }

    private static int limit(java.sql.ResultSet rs, HomeSectionKey key) {
        try {
            return rs.getInt(2);
        } catch (java.sql.SQLException e) {
            throw new IllegalStateException("home_section row of " + key.code() + " is unreadable", e);
        }
    }

    public List<BannerRow> banners(String city, String l, int limit) {
        return jdbc.sql("SELECT id, title_" + l + ", subtitle_" + l + ", cta_" + l + ", image_key, action_type, action_target, campaign_id FROM home_banner"
                + " WHERE active AND (cities IS NULL OR :c = ANY(cities))"
                + " AND (starts_at IS NULL OR starts_at <= current_timestamp) AND (ends_at IS NULL OR ends_at > current_timestamp)"
                + " AND (campaign_id IS NULL OR EXISTS (SELECT 1 FROM mkt_campaign mc WHERE mc.id = campaign_id AND mc.status = 'ACTIVE'))"
                + " ORDER BY sort_order, created_at, id LIMIT :n")
                .param("c", city).param("n", limit)
                .query((rs, i) -> new BannerRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                        new Action(rs.getString(6), rs.getObject(7, UUID.class)), rs.getObject(8, UUID.class))).list();
    }

    public List<Category> categories(String city, String l, int limit) {
        return jdbc.sql("SELECT id, title_" + l + ", icon_key FROM service_category"
                + " WHERE active AND show_on_home AND (cities IS NULL OR :c = ANY(cities)) ORDER BY home_order, sort_order, id LIMIT :n")
                .param("c", city).param("n", limit)
                .query((rs, i) -> new Category(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3))).list();
    }

    /** Popular = services customers order: recent orders first, then all orders; a service never ordered is not popular. */
    public List<CardRow> popular(String city, String l, int limit, long offset) {
        return jdbc.sql("SELECT " + HomeSql.columns(l) + HomeSql.FROM + """
                 JOIN LATERAL (SELECT count(*) AS total,
                                     count(*) FILTER (WHERE b.created_at > current_timestamp - make_interval(days => :days)) AS recent
                              FROM booking_request b WHERE b.offer_id = o.id AND b.status NOT IN ('declined', 'cancelled')) d ON d.total > 0
                WHERE """ + HomeSql.VISIBLE + " ORDER BY d.recent DESC, d.total DESC, o.featured DESC, o.created_at, o.id LIMIT :n OFFSET :off")
                .param("c", city).param("days", HomeRules.DEMAND_WINDOW_DAYS).param("n", limit).param("off", offset)
                .query(HomeSql::card).list();
    }

    public List<CardRow> newServices(String city, String l, int limit, long offset) {
        return jdbc.sql("SELECT " + HomeSql.columns(l) + HomeSql.FROM + " WHERE " + HomeSql.VISIBLE
                + " AND o.created_at > current_timestamp - make_interval(days => :days) ORDER BY o.created_at DESC, o.id LIMIT :n OFFSET :off")
                .param("c", city).param("days", HomeRules.NEW_SERVICE_DAYS).param("n", limit).param("off", offset)
                .query(HomeSql::card).list();
    }

    private static final String LIVE_COLLECTION = " h.active AND (h.city IS NULL OR h.city = :c)"
            + " AND (h.starts_at IS NULL OR h.starts_at <= current_timestamp) AND (h.ends_at IS NULL OR h.ends_at > current_timestamp)";

    /** Curated picks of a block in collection order; "recommended" is completed with the services Control marks as featured. */
    public List<CardRow> curated(String section, String city, String l, int limit, long offset) {
        String featured = section.equals(HomeSectionKey.RECOMMENDED.code())
                ? " UNION ALL SELECT id, 1, 0, 0 FROM service_offer WHERE featured" : "";
        return jdbc.sql("WITH picks AS (SELECT DISTINCT ON (offer_id) offer_id, grp, collection_order, position FROM ("
                + " SELECT i.offer_id, 0 AS grp, h.sort_order AS collection_order, i.position FROM home_collection h"
                + " JOIN home_collection_item i ON i.collection_id = h.id WHERE h.section = :section AND" + LIVE_COLLECTION + featured
                + ") u ORDER BY offer_id, grp, collection_order, position) SELECT " + HomeSql.columns(l) + HomeSql.FROM
                + " JOIN picks p ON p.offer_id = o.id WHERE " + HomeSql.VISIBLE
                + " ORDER BY p.grp, p.collection_order, p.position, o.created_at, o.id LIMIT :n OFFSET :off")
                .param("section", section).param("c", city).param("n", limit).param("off", offset)
                .query(HomeSql::card).list();
    }

    /** The name of the first running collection that has one; null keeps the app's own heading. */
    public String collectionTitle(String section, String city, String l) {
        return jdbc.sql("SELECT h.title_" + l + " FROM home_collection h WHERE h.section = :section AND h.title_ru IS NOT NULL AND"
                + LIVE_COLLECTION + " ORDER BY (h.city IS NULL), h.sort_order, h.created_at, h.id LIMIT 1")
                .param("section", section).param("c", city).query(String.class).optional().orElse(null);
    }

    /** Running price offers: only fixed-price services, so the shown discount is the one the order gets. */
    public List<OfferRow> offers(String city, String l, int limit) {
        return jdbc.sql("SELECT s.id AS offer_row, o.id AS service_id, " + HomeSql.title(l) + " AS title, s.percent, s.subtitle_" + l + " AS subtitle,"
                + " offer_price(o.id, o.price_type, o.price_from) AS price, o.price_from AS base_price, o.currency, " + HomeSql.IMAGE + " AS image_key, s.ends_at"
                + HomeSql.FROM + " JOIN home_special_offer s ON s.offer_id = o.id WHERE " + HomeSql.VISIBLE
                + " AND o.price_type = 'fixed' AND s.active AND s.starts_at <= current_timestamp AND s.ends_at > current_timestamp"
                + " ORDER BY s.sort_order, s.ends_at, s.id LIMIT :n")
                .param("c", city).param("n", limit)
                .query((rs, i) -> new OfferRow(rs.getObject("offer_row", UUID.class), rs.getObject("service_id", UUID.class), rs.getString("title"),
                        rs.getInt("percent"), rs.getString("subtitle"), rs.getInt("price"), rs.getInt("base_price"), rs.getString("currency").trim(),
                        rs.getString("image_key"), rs.getObject("ends_at", OffsetDateTime.class))).list();
    }
}
