package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.HomeViews.*;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The reads of the client Home screen. */
@Repository
public class HomeRepository {
    private final JdbcClient jdbc;

    HomeRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<String> profileCity(String subject) {
        return jdbc.sql("SELECT c.slug FROM user_profile p JOIN city c ON c.slug = p.city AND c.active WHERE p.subject = :s")
                .param("s", subject).query(String.class).optional();
    }

    public boolean cityActive(String slug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :c AND active)")
                .param("c", slug).query(Boolean.class).single();
    }

    /** {@code l} is a validated language (CatalogLanguage), so the column suffix is never user text. */
    public Optional<City> city(String slug, String l) {
        return jdbc.sql("SELECT slug, name_" + l + " FROM city WHERE slug = :c").param("c", slug)
                .query((rs, i) -> new City(rs.getString(1), rs.getString(2))).optional();
    }

    public long unread(String me) {
        return jdbc.sql("""
                SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE b.consumer_subject = :s AND e.actor_role <> 'consumer'
                  AND NOT EXISTS(SELECT 1 FROM notification_seen WHERE subject=:s AND app='client' AND event_id=e.id)
                  AND e.id > coalesce((SELECT last_read_event_id FROM notification_cursor WHERE subject = :s AND app='client'), 0)""")
                .param("s", me).query(Long.class).single();
    }

    public List<Banner> banners(String citySlug, String l, UnaryOperator<String> imageUrl) {
        return jdbc.sql("SELECT id, title_" + l + ", subtitle_" + l + ", cta_" + l + ", image_key, action_type, action_target, campaign_id FROM home_banner"
                + " WHERE active AND (cities IS NULL OR :c = ANY(cities))"
                + " AND (starts_at IS NULL OR starts_at <= current_timestamp) AND (ends_at IS NULL OR ends_at > current_timestamp)"
                + " AND (campaign_id IS NULL OR EXISTS (SELECT 1 FROM mkt_campaign mc WHERE mc.id = campaign_id AND mc.status = 'ACTIVE')) ORDER BY sort_order, created_at, id LIMIT 10")
                .param("c", citySlug)
                .query((rs, i) -> new Banner(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), imageUrl.apply(rs.getString(5)),
                        new Action(rs.getString(6), rs.getObject(7, UUID.class)), rs.getObject(8, UUID.class))).list();
    }

    public List<Category> categories(String citySlug, String l) {
        return jdbc.sql("SELECT id, title_" + l + ", icon_key FROM service_category"
                + " WHERE active AND show_on_home AND (cities IS NULL OR :c = ANY(cities)) ORDER BY home_order, sort_order, id LIMIT 8")
                .param("c", citySlug)
                .query((rs, i) -> new Category(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3))).list();
    }

    public List<Popular> popular(String me, String citySlug, int limit, UnaryOperator<String> imageUrl) {
        // Popular = the city's active offers: featured first, then by live demand (orders not declined/cancelled), then oldest first.
        return jdbc.sql("""
                SELECT o.id, o.title, o.price_from, o.price_type, o.currency, o.image_key,
                       EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = :s AND f.offer_id = o.id)
                FROM service_offer o
                WHERE o.active AND o.city = :c
                ORDER BY o.featured DESC,
                         (SELECT count(*) FROM booking_request b WHERE b.offer_id = o.id AND b.status NOT IN ('declined', 'cancelled')) DESC,
                         o.created_at, o.id
                LIMIT :n""")
                .param("s", me).param("c", citySlug).param("n", limit)
                .query((rs, i) -> new Popular(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getString(4), rs.getString(5).trim(), imageUrl.apply(rs.getString(6)),
                        rs.getBoolean(7))).list();
    }
}
