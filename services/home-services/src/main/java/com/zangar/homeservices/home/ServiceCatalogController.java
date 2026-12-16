package com.zangar.homeservices.home;

import com.zangar.homeservices.web.ApiException;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@RestController
class ServiceCatalogController {
    private final JdbcClient jdbc;
    private final HomeController home;

    ServiceCatalogController(JdbcClient jdbc, HomeController home) {
        this.jdbc = jdbc;
        this.home = home;
    }

    record Filter(UUID id, String title) {}
    record Category(UUID id, String slug, String title, String description, String icon, String imageUrl,
                    BigDecimal rating, long reviewCount, int sortOrder, boolean available) {}
    record CategoryPage(String city, List<Filter> filters, List<Category> items, boolean hasMore) {}

    @GetMapping("/api/v1/me/catalog/categories")
    @Transactional(readOnly = true)
    CategoryPage categories(@AuthenticationPrincipal Jwt jwt,
                            @RequestParam(required = false) String city,
                            @RequestParam(defaultValue = "ru") String lang,
                            @RequestParam(defaultValue = "") String query,
                            @RequestParam(required = false) UUID categoryId,
                            @RequestParam(defaultValue = "0") int page,
                            @RequestParam(defaultValue = "20") int size) {
        String language = HomeController.lang(lang);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String citySlug = city == null ? home.citySlug(jwt == null ? "" : jwt.getSubject()) : city;
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :city AND active)")
                .param("city", citySlug).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }

        String title = language.equals("ru") ? "coalesce(c.catalog_title_ru, c.title_ru)" : "c.title_" + language;
        String available = "c.active AND (c.cities IS NULL OR :city = ANY(c.cities))";
        String order = "coalesce(c.catalog_order, c.sort_order), c.id";
        List<Filter> filters = jdbc.sql("SELECT c.id, " + title + " FROM service_category c WHERE " + available
                        + " ORDER BY " + order).param("city", citySlug)
                .query((rs, i) -> new Filter(rs.getObject(1, UUID.class), rs.getString(2))).list();

        String description = "c.description_" + language;
        String matches = """
                AND (strpos(lower(concat_ws(' ', c.title_ru, c.catalog_title_ru, c.title_kk, c.title_en,
                       c.description_ru, c.description_kk, c.description_en)), lower(:query)) > 0
                     OR EXISTS (SELECT 1 FROM service_offer o WHERE o.active AND o.city = :city
                       AND o.category_id = c.id AND strpos(lower(o.title), lower(:query)) > 0))
                """;
        List<Category> categories = jdbc.sql("""
                WITH selected AS (
                    SELECT c.id, c.slug, %s AS title, %s AS description,
                           c.icon_key, c.image_key, coalesce(c.catalog_order, c.sort_order) AS position
                    FROM service_category c
                    WHERE %s AND (CAST(:category AS uuid) IS NULL OR c.id = :category)
                    %s
                    ORDER BY %s LIMIT :limit OFFSET :offset
                ), ratings AS (
                    SELECT o.category_id, round(avg(r.rating), 1) AS rating, count(*) AS review_count
                    FROM selected s
                    JOIN service_offer o ON o.category_id = s.id AND o.city = :city
                    JOIN booking_request b ON b.offer_id = o.id AND b.status = 'completed'
                    JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
                    GROUP BY o.category_id
                )
                SELECT s.*, r.rating, coalesce(r.review_count, 0) AS review_count
                FROM selected s LEFT JOIN ratings r ON r.category_id = s.id
                ORDER BY s.position, s.id
                """.formatted(title, description, available, matches, order))
                .param("city", citySlug).param("category", categoryId).param("query", query.strip())
                .param("limit", size + 1).param("offset", (long) page * size)
                .query((rs, i) -> new Category(rs.getObject("id", UUID.class), rs.getString("slug"),
                        rs.getString("title"), rs.getString("description"), rs.getString("icon_key"),
                        i < size ? home.imageUrl(rs.getString("image_key")) : null, rs.getBigDecimal("rating"),
                        rs.getLong("review_count"), rs.getInt("position"), true)).list();
        return new CategoryPage(citySlug, filters, List.copyOf(categories.subList(0, Math.min(size, categories.size()))),
                categories.size() > size);
    }

    record ServiceItem(UUID id, String title, String description, UUID categoryId, int priceFrom, String priceType, String currency,
                       String imageUrl, BigDecimal rating, long reviewCount, boolean favorite) {}
    record ServicePage(String city, long total, List<ServiceItem> items, boolean hasMore) {}

    /**
     * Concrete services of a category (or matching a search) in a city: only active offers, with the main photo, price, published
     * rating and the caller's favourite flag. The category list above stays the entry point; this answers "what is inside a category".
     */
    @GetMapping("/api/v1/me/catalog/services")
    @Transactional(readOnly = true)
    ServicePage services(@AuthenticationPrincipal Jwt jwt,
                         @RequestParam(required = false) String city,
                         @RequestParam(defaultValue = "ru") String lang,
                         @RequestParam(defaultValue = "") String query,
                         @RequestParam(required = false) UUID categoryId,
                         @RequestParam(defaultValue = "popular") String sort,
                         @RequestParam(required = false) Integer minPrice,
                         @RequestParam(required = false) Integer maxPrice,
                         @RequestParam(required = false) BigDecimal minRating,
                         @RequestParam(defaultValue = "0") int page,
                         @RequestParam(defaultValue = "20") int size) {
        String language = HomeController.lang(lang);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))
                || (minPrice != null && minPrice < 0) || (maxPrice != null && maxPrice < 0)
                || (minPrice != null && maxPrice != null && maxPrice < minPrice)
                || (minRating != null && (minRating.signum() < 0 || minRating.compareTo(BigDecimal.valueOf(5)) > 0))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String order = switch (sort) {
            case "popular" -> "o.featured DESC, demand DESC, o.created_at, o.id";
            case "price_asc" -> "o.price_from, o.created_at, o.id";
            case "price_desc" -> "o.price_from DESC, o.created_at, o.id";
            case "rating" -> "rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, o.created_at, o.id";
            default -> throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid sort");
        };
        String me = jwt == null ? "" : jwt.getSubject();
        String citySlug = city == null ? home.citySlug(me) : city;
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :city AND active)")
                .param("city", citySlug).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        String title = language.equals("ru") ? "o.title" : "coalesce(o.title_" + language + ", o.title)";
        String summary = language.equals("ru") ? "o.summary" : "coalesce(o.summary_" + language + ", o.summary)";
        String where = """
                o.active AND o.city = :city
                  AND (CAST(:category AS uuid) IS NULL OR o.category_id = :category)
                  AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR :city = ANY(c.cities))))
                  AND (:query = '' OR strpos(lower(concat_ws(' ', o.title, o.title_kk, o.title_en, o.summary, o.summary_kk, o.summary_en)), lower(:query)) > 0)
                  AND (CAST(:minPrice AS integer) IS NULL OR o.price_from >= :minPrice)
                  AND (CAST(:maxPrice AS integer) IS NULL OR o.price_from <= :maxPrice)
                  AND (CAST(:minRating AS numeric) IS NULL OR rt.rating >= :minRating)
                """;
        long total = jdbc.sql("SELECT count(*) FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id "
                        + "LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating FROM booking_request b "
                        + "JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published "
                        + "WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true WHERE " + where)
                .param("city", citySlug).param("category", categoryId).param("query", query.strip())
                .param("minPrice", minPrice).param("maxPrice", maxPrice).param("minRating", minRating)
                .query(Long.class).single();
        List<ServiceItem> rows = jdbc.sql("""
                SELECT o.id, %s AS title, %s AS summary, o.category_id, o.price_from, o.price_type, o.currency,
                       coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
                                 ORDER BY g.sort_order, g.id LIMIT 1), o.image_key) AS image_key,
                       rt.rating, coalesce(rt.n, 0) AS reviews,
                       EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = :s AND f.offer_id = o.id) AS favorite,
                       (SELECT count(*) FROM booking_request b WHERE b.offer_id = o.id AND b.status NOT IN ('declined', 'cancelled')) AS demand
                FROM service_offer o
                LEFT JOIN service_category c ON c.id = o.category_id
                LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
                    JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
                    WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true
                WHERE %s
                ORDER BY %s LIMIT :limit OFFSET :offset
                """.formatted(title, summary, where, order))
                .param("s", me).param("city", citySlug).param("category", categoryId).param("query", query.strip())
                .param("minPrice", minPrice).param("maxPrice", maxPrice).param("minRating", minRating)
                .param("limit", size + 1).param("offset", (long) page * size)
                .query((rs, i) -> new ServiceItem(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("summary"),
                        rs.getObject("category_id", UUID.class), rs.getInt("price_from"), rs.getString("price_type"),
                        rs.getString("currency").trim(), i < size ? home.imageUrl(rs.getString("image_key")) : null,
                        rs.getBigDecimal("rating"), rs.getLong("reviews"), rs.getBoolean("favorite"))).list();
        return new ServicePage(citySlug, total, List.copyOf(rows.subList(0, Math.min(size, rows.size()))), rows.size() > size);
    }

    record MasterItem(UUID id, String name, String photoUrl, String specialty, boolean verified, BigDecimal rating,
                      long reviewCount, Integer experienceYears, String partnerName) {}
    record MasterPage(String city, long total, List<MasterItem> items, boolean hasMore) {}

    /**
     * Active specialists of partners who sell in the city, for the Masters search tab. Only the public name
     * ("Алмат С.") leaves the server; the rating counts published reviews on completed jobs only.
     */
    @GetMapping("/api/v1/me/catalog/masters")
    @Transactional(readOnly = true)
    MasterPage masters(@AuthenticationPrincipal Jwt jwt,
                       @RequestParam(required = false) String city,
                       @RequestParam(defaultValue = "ru") String lang,
                       @RequestParam(defaultValue = "") String query,
                       @RequestParam(defaultValue = "0") int page,
                       @RequestParam(defaultValue = "20") int size) {
        String language = HomeController.lang(lang);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String citySlug = city == null ? home.citySlug(jwt == null ? "" : jwt.getSubject()) : city;
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :city AND active)")
                .param("city", citySlug).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        String specialty = language.equals("ru") ? "s.specialty_ru" : "coalesce(s.specialty_" + language + ", s.specialty_ru)";
        String where = """
                s.active
                  AND EXISTS (SELECT 1 FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                              WHERE o.partner_id = s.partner_id AND o.active AND o.city = :city
                                AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR :city = ANY(c.cities)))))
                  AND (:query = '' OR strpos(lower(concat_ws(' ', s.name, s.specialty_ru, s.specialty_kk, s.specialty_en)), lower(:query)) > 0)
                """;
        long total = jdbc.sql("SELECT count(*) FROM specialist s WHERE " + where)
                .param("city", citySlug).param("query", query.strip()).query(Long.class).single();
        List<MasterItem> rows = jdbc.sql("""
                SELECT s.id, s.name, s.photo_key, %s AS specialty, s.verified, s.experience_years, p.name AS partner_name,
                       rt.rating, coalesce(rt.n, 0) AS reviews
                FROM specialist s
                JOIN partner p ON p.id = s.partner_id
                LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
                    JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
                    WHERE b.specialist_id = s.id AND b.status = 'completed') rt ON true
                WHERE %s
                ORDER BY rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, s.name, s.id
                LIMIT :limit OFFSET :offset
                """.formatted(specialty, where))
                .param("city", citySlug).param("query", query.strip())
                .param("limit", size + 1).param("offset", (long) page * size)
                .query((rs, i) -> new MasterItem(rs.getObject("id", UUID.class), ServiceDetailsController.publicName(rs.getString("name")),
                        i < size ? home.imageUrl(rs.getString("photo_key")) : null, rs.getString("specialty"),
                        rs.getBoolean("verified"), rs.getBigDecimal("rating"), rs.getLong("reviews"),
                        (Integer) rs.getObject("experience_years"), rs.getString("partner_name")))
                .list();
        return new MasterPage(citySlug, total, List.copyOf(rows.subList(0, Math.min(size, rows.size()))), rows.size() > size);
    }

    record CompanyItem(UUID id, String name, String city, long serviceCount, BigDecimal rating, long reviewCount, String imageUrl) {}
    record CompanyPage(String city, long total, List<CompanyItem> items, boolean hasMore) {}

    /**
     * Partners selling active services in the city, for the Companies search tab. The rating counts published
     * reviews on completed orders of the partner's offers; the cover is the first active offer's main photo.
     */
    @GetMapping("/api/v1/me/catalog/companies")
    @Transactional(readOnly = true)
    CompanyPage companies(@AuthenticationPrincipal Jwt jwt,
                          @RequestParam(required = false) String city,
                          @RequestParam(defaultValue = "") String query,
                          @RequestParam(defaultValue = "0") int page,
                          @RequestParam(defaultValue = "20") int size) {
        if (query.length() > 120 || page < 0 || size < 1 || size > 100
                || (city != null && !city.matches("[a-z][a-z-]{1,39}"))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String citySlug = city == null ? home.citySlug(jwt == null ? "" : jwt.getSubject()) : city;
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :city AND active)")
                .param("city", citySlug).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found");
        }
        String where = """
                EXISTS (SELECT 1 FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.partner_id = p.id AND o.active AND o.city = :city
                          AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR :city = ANY(c.cities)))))
                  AND (:query = '' OR strpos(lower(p.name), lower(:query)) > 0)
                """;
        long total = jdbc.sql("SELECT count(*) FROM partner p WHERE " + where)
                .param("city", citySlug).param("query", query.strip()).query(Long.class).single();
        List<CompanyItem> rows = jdbc.sql("""
                SELECT p.id, p.name,
                       (SELECT count(*) FROM service_offer o WHERE o.partner_id = p.id AND o.active AND o.city = :city) AS services,
                       (SELECT coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o2.id AND g.available
                                         ORDER BY g.sort_order, g.id LIMIT 1), o2.image_key)
                        FROM service_offer o2 WHERE o2.partner_id = p.id AND o2.active AND o2.city = :city
                        ORDER BY o2.featured DESC, o2.created_at, o2.id LIMIT 1) AS image_key,
                       rt.rating, coalesce(rt.n, 0) AS reviews
                FROM partner p
                LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
                    JOIN service_offer o3 ON o3.id = b.offer_id
                    JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
                    WHERE o3.partner_id = p.id AND b.status = 'completed') rt ON true
                WHERE %s
                ORDER BY rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, p.name, p.id
                LIMIT :limit OFFSET :offset
                """.formatted(where))
                .param("city", citySlug).param("query", query.strip())
                .param("limit", size + 1).param("offset", (long) page * size)
                .query((rs, i) -> new CompanyItem(rs.getObject("id", UUID.class), rs.getString("name"), citySlug,
                        rs.getLong("services"), rs.getBigDecimal("rating"), rs.getLong("reviews"),
                        i < size ? home.imageUrl(rs.getString("image_key")) : null))
                .list();
        return new CompanyPage(citySlug, total, List.copyOf(rows.subList(0, Math.min(size, rows.size()))), rows.size() > size);
    }

    /**
     * One review for Control moderation. No consumer identity is exposed (the consumer
     * subject stays in Keycloak); order number, service and partner give the context.
     */
    record ControlReview(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName,
                         int rating, String comment, boolean punctual, boolean quality, boolean tidy,
                         boolean published, String createdAt) {}

    record ReviewSummary(long total, BigDecimal average, long positive, long neutral, long negative) {}

    @GetMapping("/api/v1/control/reviews/summary")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true)
    ReviewSummary reviewSummary() {
        return jdbc.sql("""
                SELECT count(*), round(avg(rating), 1), count(*) FILTER (WHERE rating >= 4),
                       count(*) FILTER (WHERE rating = 3), count(*) FILTER (WHERE rating <= 2)
                FROM review
                """).query((rs, i) -> new ReviewSummary(rs.getLong(1), rs.getBigDecimal(2),
                        rs.getLong(3), rs.getLong(4), rs.getLong(5))).single();
    }

    @GetMapping("/api/v1/control/reviews")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true)
    List<ControlReview> controlReviews(@RequestParam(required = false) Boolean published,
                                       @RequestParam(required = false) Integer rating,
                                       @RequestParam(defaultValue = "") String q,
                                       @RequestParam(defaultValue = "200") int limit,
                                       @RequestParam(defaultValue = "0") int offset) {
        if ((rating != null && (rating < 1 || rating > 5)) || q.length() > 120 || limit < 1 || limit > 200 || offset < 0) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid review filters");
        }
        return jdbc.sql("""
                SELECT r.id, r.booking_id, b.order_number, o.title, p.name, r.rating, r.comment,
                       r.punctual, r.quality, r.tidy, r.published, r.created_at
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = o.partner_id
                WHERE (CAST(:published AS boolean) IS NULL OR r.published = :published)
                  AND (CAST(:rating AS integer) IS NULL OR r.rating = :rating)
                  AND (:q = '' OR strpos(lower(concat_ws(' ', r.comment, b.order_number, o.title, p.name)), lower(:q)) > 0)
                ORDER BY r.created_at DESC, r.id DESC
                LIMIT :limit OFFSET :offset
                """)
                .param("published", published).param("rating", rating).param("q", q.strip())
                .param("limit", limit).param("offset", offset)
                .query((rs, i) -> new ControlReview(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getInt(6), rs.getString(7),
                        rs.getBoolean(8), rs.getBoolean(9), rs.getBoolean(10), rs.getBoolean(11),
                        rs.getObject(12, java.time.OffsetDateTime.class).toString()))
                .list();
    }

    record ControlReviewPhoto(UUID id, long sizeBytes) {}
    record ModerationEvent(boolean published, String createdAt) {}

    /** Full review with its order context for Control (slot 078); still no consumer identity. */
    record ControlReviewDetail(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName,
                               int rating, String comment, boolean punctual, boolean quality, boolean tidy,
                               boolean published, String createdAt, String orderStatus, String slot,
                               String street, String apartment, List<ModerationEvent> moderationHistory, List<ControlReviewPhoto> photos) {}

    @GetMapping("/api/v1/control/reviews/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true, isolation = org.springframework.transaction.annotation.Isolation.REPEATABLE_READ)
    ControlReviewDetail controlReview(@PathVariable UUID id) {
        List<ControlReviewPhoto> photos = jdbc.sql("""
                SELECT id, size_bytes FROM review_photo
                WHERE review_id = :id AND status = 'uploaded' ORDER BY created_at, id
                """).param("id", id)
                .query((rs, i) -> new ControlReviewPhoto(rs.getObject(1, UUID.class), rs.getLong(2))).list();
        List<ModerationEvent> history = jdbc.sql("""
                SELECT published, created_at FROM review_moderation_event
                WHERE review_id = :id ORDER BY id DESC LIMIT 20
                """).param("id", id)
                .query((rs, i) -> new ModerationEvent(rs.getBoolean(1), rs.getObject(2, java.time.OffsetDateTime.class).toString()))
                .list();
        return jdbc.sql("""
                SELECT r.id, r.booking_id, b.order_number, o.title, p.name, r.rating, r.comment,
                       r.punctual, r.quality, r.tidy, r.published, r.created_at,
                       b.status, b.slot_start, b.street, b.apartment
                FROM review r
                JOIN booking_request b ON b.id = r.booking_id
                JOIN service_offer o ON o.id = b.offer_id
                JOIN partner p ON p.id = o.partner_id
                WHERE r.id = :id
                """)
                .param("id", id)
                .query((rs, i) -> new ControlReviewDetail(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class),
                        rs.getString(3), rs.getString(4), rs.getString(5), rs.getInt(6), rs.getString(7),
                        rs.getBoolean(8), rs.getBoolean(9), rs.getBoolean(10), rs.getBoolean(11),
                        rs.getObject(12, java.time.OffsetDateTime.class).toString(), rs.getString(13),
                        rs.getObject(14, java.time.OffsetDateTime.class).toString(), rs.getString(15), rs.getString(16), history, photos))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }

    record Publication(@NotNull Boolean published) {}

    @PutMapping("/api/v1/control/reviews/{id}/publication")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<Void> publishReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                       @Valid @RequestBody Publication publication) {
        boolean previous = jdbc.sql("SELECT published FROM review WHERE id = :id FOR UPDATE")
                .param("id", id).query(Boolean.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
        if (previous != publication.published()) {
            jdbc.sql("UPDATE review SET published = :published WHERE id = :id")
                    .param("published", publication.published()).param("id", id).update();
            jdbc.sql("""
                    INSERT INTO review_moderation_event (review_id, actor_subject, published)
                    VALUES (:id, :actor, :published)
                    """).param("id", id).param("actor", jwt.getSubject()).param("published", publication.published()).update();
        }
        return ResponseEntity.noContent().build();
    }
}
