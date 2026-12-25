package com.zangar.homeservices.catalog.api;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Locale;
import java.util.Set;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/**
 * Client Home screen: one aggregated read plus the favourites toggle. Everything comes from PostgreSQL; image URLs are short-lived
 * object-storage read URLs (private bucket). The subject always comes from the token, the city from the user's own profile.
 */
@RestController
@RequestMapping("/api/v1")
class HomeController {
    private static final Logger log = LoggerFactory.getLogger(HomeController.class);
    static final String DEFAULT_CITY = "almaty";
    static final int POPULAR_LIMIT = 10;
    private static final Set<String> LANGS = Set.of("ru", "kk", "en");

    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    HomeController(JdbcClient jdbc, PhotoStorage storage) { this.jdbc = jdbc; this.storage = storage; }

    record City(String slug, String name) {}

    record Action(String type, UUID target) {}

    record Banner(UUID id, String title, String subtitle, String cta, String imageUrl, Action action, UUID campaignId) {}

    record Category(UUID id, String title, String icon) {}

    record Popular(UUID id, String title, int priceFrom, String priceType, String currency, String imageUrl, boolean favorite) {}

    record HomeView(City city, long unreadNotifications, List<Banner> banners, List<Category> categories, List<Popular> popular) {}

    static String lang(String raw) {
        String l = raw == null ? "ru" : raw.strip().toLowerCase(Locale.ROOT);
        if (!LANGS.contains(l)) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_language", "Language must be ru, kk or en");
        return l;
    }

    /** The image is optional: if storage is not enabled or the key is absent the field is null, never a made-up URL. */
    String imageUrl(String key) {
        if (key == null) return null;
        try {
            return storage.viewUrl(key).url();
        } catch (ApiException e) {
            log.info("home image unavailable: {}", e.getMessage());
            return null;
        }
    }

    String citySlug(String subject) {
        return jdbc.sql("SELECT c.slug FROM user_profile p JOIN city c ON c.slug = p.city AND c.active WHERE p.subject = :s")
                .param("s", subject).query(String.class).optional().orElse(DEFAULT_CITY);
    }

    /**
     * Public guest read: anonymous callers get the default (or requested) city with unread 0 and no
     * favourite flags; a consumer token personalizes city, unread count and favourite flags as before.
     */
    @GetMapping("/me/home")
    HomeView home(@AuthenticationPrincipal Jwt jwt, @RequestParam(defaultValue = "ru") String lang,
                  @RequestParam(name = "city", required = false) String cityParam) {
        String l = lang(lang);
        String me = jwt == null ? "" : jwt.getSubject();
        if (cityParam != null && !cityParam.matches("[a-z][a-z-]{1,39}")) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid city");
        }
        String slug = cityParam == null ? citySlug(me) : cityParam;
        if (cityParam != null && !jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :c AND active)")
                .param("c", slug).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        // The language is validated against a fixed set above, so the column suffix is never user text.
        City city = jdbc.sql("SELECT slug, name_" + l + " FROM city WHERE slug = :c").param("c", slug)
                .query((rs, i) -> new City(rs.getString(1), rs.getString(2))).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.SERVICE_UNAVAILABLE, "city_not_configured", "The default city is not configured"));

        long unread = jdbc.sql("""
                SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id
                WHERE b.consumer_subject = :s AND e.actor_role <> 'consumer'
                  AND NOT EXISTS(SELECT 1 FROM notification_seen WHERE subject=:s AND app='client' AND event_id=e.id)
                  AND e.id > coalesce((SELECT last_read_event_id FROM notification_cursor WHERE subject = :s AND app='client'), 0)""")
                .param("s", me).query(Long.class).single();

        List<Banner> banners = jdbc.sql("SELECT id, title_" + l + ", subtitle_" + l + ", cta_" + l + ", image_key, action_type, action_target, campaign_id FROM home_banner"
                + " WHERE active AND (cities IS NULL OR :c = ANY(cities))"
                + " AND (starts_at IS NULL OR starts_at <= current_timestamp) AND (ends_at IS NULL OR ends_at > current_timestamp)"
                + " AND (campaign_id IS NULL OR EXISTS (SELECT 1 FROM mkt_campaign mc WHERE mc.id = campaign_id AND mc.status = 'ACTIVE')) ORDER BY sort_order, created_at, id LIMIT 10")
                .param("c", city.slug())
                .query((rs, i) -> new Banner(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), imageUrl(rs.getString(5)),
                        new Action(rs.getString(6), rs.getObject(7, UUID.class)), rs.getObject(8, UUID.class))).list();

        List<Category> categories = jdbc.sql("SELECT id, title_" + l + ", icon_key FROM service_category"
                + " WHERE active AND show_on_home AND (cities IS NULL OR :c = ANY(cities)) ORDER BY home_order, sort_order, id LIMIT 8")
                .param("c", city.slug())
                .query((rs, i) -> new Category(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3))).list();

        // Popular = the city's active offers: featured first, then by live demand (orders not declined/cancelled), then oldest first.
        List<Popular> popular = jdbc.sql("""
                SELECT o.id, o.title, o.price_from, o.price_type, o.currency, o.image_key,
                       EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = :s AND f.offer_id = o.id)
                FROM service_offer o
                WHERE o.active AND o.city = :c
                ORDER BY o.featured DESC,
                         (SELECT count(*) FROM booking_request b WHERE b.offer_id = o.id AND b.status NOT IN ('declined', 'cancelled')) DESC,
                         o.created_at, o.id
                LIMIT :n""")
                .param("s", me).param("c", city.slug()).param("n", POPULAR_LIMIT)
                .query((rs, i) -> new Popular(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3), rs.getString(4), rs.getString(5).trim(), imageUrl(rs.getString(6)),
                        rs.getBoolean(7))).list();
        return new HomeView(city, unread, banners, categories, popular);
    }

    /**
     * The caller's favourite services, newest favourite first, in the same item shape as the catalog list.
     * Only active offers come back: a favourite whose service was deactivated drops out instead of opening a
     * details screen that would answer 404. The subject always comes from the token.
     */
    @GetMapping("/me/favorites")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional(readOnly = true)
    List<ServiceCatalogController.ServiceItem> favorites(@AuthenticationPrincipal Jwt jwt,
                                                         @RequestParam(defaultValue = "ru") String langParam) {
        String language = lang(langParam);
        String title = language.equals("ru") ? "o.title" : "coalesce(o.title_" + language + ", o.title)";
        String summary = language.equals("ru") ? "o.summary" : "coalesce(o.summary_" + language + ", o.summary)";
        return jdbc.sql("""
                SELECT o.id, %s AS title, %s AS summary, o.category_id, o.price_from, o.price_type, o.currency,
                       coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
                                 ORDER BY g.sort_order, g.id LIMIT 1), o.image_key) AS image_key,
                       rt.rating, coalesce(rt.n, 0) AS reviews, true AS favorite
                FROM user_favorite f
                JOIN service_offer o ON o.id = f.offer_id AND o.active
                LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
                    JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
                    WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true
                WHERE f.subject = :s
                ORDER BY f.created_at DESC, o.id
                """.formatted(title, summary))
                .param("s", jwt.getSubject())
                .query((rs, i) -> new ServiceCatalogController.ServiceItem(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("summary"),
                        rs.getObject("category_id", UUID.class), rs.getInt("price_from"), rs.getString("price_type"),
                        rs.getString("currency").trim(), imageUrl(rs.getString("image_key")),
                        rs.getBigDecimal("rating"), rs.getLong("reviews"), true)).list();
    }

    /** Idempotent: marking an already favourite service again is a no-op. Only active services can be added. */
    @PutMapping("/me/favorites/{serviceId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> addFavorite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId) {
        boolean exists = jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :id AND active").param("id", serviceId).query(Long.class).single() > 0;
        if (!exists) throw new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found");
        jdbc.sql("INSERT INTO user_favorite(subject, offer_id) VALUES (:s, :o) ON CONFLICT DO NOTHING").param("s", jwt.getSubject()).param("o", serviceId).update();
        return ResponseEntity.noContent().build();
    }

    /** Idempotent: removing a service that is not a favourite is a no-op. */
    @DeleteMapping("/me/favorites/{serviceId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional
    ResponseEntity<Void> removeFavorite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId) {
        jdbc.sql("DELETE FROM user_favorite WHERE subject = :s AND offer_id = :o").param("s", jwt.getSubject()).param("o", serviceId).update();
        return ResponseEntity.noContent().build();
    }
}
