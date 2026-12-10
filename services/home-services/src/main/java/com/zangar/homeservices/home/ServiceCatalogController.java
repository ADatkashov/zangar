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
    @PreAuthorize("hasAuthority('ROLE_consumer')")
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
        String citySlug = city == null ? home.citySlug(jwt.getSubject()) : city;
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

    record Publication(@NotNull Boolean published) {}

    @PutMapping("/api/v1/control/reviews/{id}/publication")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<Void> publishReview(@PathVariable UUID id, @Valid @RequestBody Publication publication) {
        if (jdbc.sql("UPDATE review SET published = :published WHERE id = :id")
                .param("published", publication.published()).param("id", id).update() == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found");
        }
        return ResponseEntity.noContent().build();
    }
}
