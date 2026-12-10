package com.zangar.homeservices.home;

import com.zangar.homeservices.web.ApiException;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Client "service details" screen: one aggregated, localised read of a service (a service_offer). Everything shown is stored data:
 * price rules, warranty and benefits come from the offer, the rating from published reviews of completed orders, the master from the
 * specialists linked to the offer. Nothing is invented; a missing part is returned as null/empty so the client can hide it.
 */
@RestController
class ServiceDetailsController {
    private final JdbcClient jdbc;
    private final HomeController home;

    ServiceDetailsController(JdbcClient jdbc, HomeController home) {
        this.jdbc = jdbc;
        this.home = home;
    }

    record City(String slug, String name) {}
    record CategoryRef(UUID id, String title) {}
    record GalleryImage(UUID id, String url, String revision, int order, boolean primary, boolean available) {}
    /** amount is whole tenge (no floating point); null when the price is not a number (negotiable, after diagnostics). */
    record Price(String type, Integer amount, String currency) {}
    record Benefit(String type, Integer months) {}
    record Work(UUID id, String title, int order) {}
    record Master(UUID id, String name, String photoUrl, String specialty, Integer experienceYears, BigDecimal rating,
                  long reviewCount, boolean verified, boolean available) {}
    record Order(boolean available, String reason) {}
    record Details(UUID id, String title, String description, CategoryRef category, City city, List<GalleryImage> gallery,
                   BigDecimal rating, long reviewCount, Price price, List<Benefit> benefits, List<Work> included,
                   Master specialist, boolean favorite, Order order) {}


    @GetMapping("/api/v1/me/catalog/services/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @Transactional(readOnly = true)
    Details details(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                    @RequestParam(required = false) String city, @RequestParam(defaultValue = "ru") String lang) {
        String l = HomeController.lang(lang);
        if (city != null && !city.matches("[a-z][a-z-]{1,39}")) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid city");
        }
        String me = jwt.getSubject();
        String selected = city == null ? home.citySlug(me) : city;
        City selectedCity = jdbc.sql("SELECT slug, name_" + l + " FROM city WHERE slug = :c AND active").param("c", selected)
                .query((rs, i) -> new City(rs.getString(1), rs.getString(2))).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "city_not_found", "City not found"));

        // Language suffixes come from a validated fixed set; the fallbacks keep a service readable while a translation is missing.
        String title = l.equals("ru") ? "o.title" : "coalesce(o.title_" + l + ", o.title)";
        String summary = l.equals("ru") ? "o.summary" : "coalesce(o.summary_" + l + ", o.summary)";
        record Row(UUID id, String title, String description, String city, UUID partnerId, UUID categoryId, String categoryTitle,
                   String imageKey, BigDecimal rating, long reviews, int price, String priceType, String currency, Integer warranty,
                   String included, boolean favorite) {}
        Row o = jdbc.sql("SELECT o.id, " + title + ", " + summary + ", o.city, o.partner_id, c.id, c.title_" + l + ", o.image_key, rt.rating, coalesce(rt.n, 0),"
                        + " o.price_from, o.price_type, o.currency, o.warranty_months, o.included,"
                        + " EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = :s AND f.offer_id = o.id)"
                        + " FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id AND c.active"
                        + " LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b"
                        + "   JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published"
                        + "   WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true"
                        + " WHERE o.id = :id AND o.active")
                .param("s", me).param("id", id)
                .query((rs, i) -> new Row(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getObject(5, UUID.class),
                        rs.getObject(6, UUID.class), rs.getString(7), rs.getString(8), rs.getBigDecimal(9), rs.getLong(10), rs.getInt(11),
                        rs.getString(12), rs.getString(13).trim(), (Integer) rs.getObject(14), rs.getString(15), rs.getBoolean(16)))
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));

        // Gallery: available images in display order; the legacy single cover stands in only while the service has no gallery rows.
        List<GalleryImage> gallery = jdbc.sql("SELECT id, image_key, revision, sort_order FROM service_offer_image WHERE offer_id = :o AND available ORDER BY sort_order, id")
                .param("o", id).query((rs, i) -> image(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4))).list();
        if (gallery.isEmpty() && o.imageKey() != null) {
            String key = o.imageKey();
            gallery = List.of(image(UUID.nameUUIDFromBytes(key.getBytes(java.nio.charset.StandardCharsets.UTF_8)), key, key.substring(key.lastIndexOf('/') + 1), 0));
        }
        final List<GalleryImage> ordered = gallery;
        gallery = java.util.stream.IntStream.range(0, ordered.size()).mapToObj(i -> {
            GalleryImage g = ordered.get(i);
            return new GalleryImage(g.id(), g.url(), g.revision(), i, i == 0, g.available());
        }).toList();

        List<Work> included = jdbc.sql("SELECT id, " + (l.equals("ru") ? "title_ru" : "coalesce(title_" + l + ", title_ru)")
                        + ", sort_order FROM offer_work WHERE offer_id = :o AND active ORDER BY sort_order, id")
                .param("o", id).query((rs, i) -> new Work(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3))).list();
        // The legacy free-text list stands in only for offers whose works were never managed: an explicit empty replacement stays empty.
        if (included.isEmpty() && o.included() != null && !o.included().isBlank()
                && !jdbc.sql("SELECT content_managed FROM service_offer WHERE id = :o").param("o", id).query(Boolean.class).single()) {
            String[] lines = o.included().split("\\R");
            java.util.ArrayList<Work> legacy = new java.util.ArrayList<>();
            for (String line : lines) {
                if (!line.isBlank()) legacy.add(new Work(UUID.nameUUIDFromBytes((id + "#" + legacy.size()).getBytes(java.nio.charset.StandardCharsets.UTF_8)), line.strip(), legacy.size()));
            }
            included = legacy;
        }

        boolean numeric = o.priceType().equals("fixed") || o.priceType().equals("from");
        Price price = new Price(o.priceType(), numeric ? o.price() : null, o.currency());
        java.util.ArrayList<Benefit> benefits = new java.util.ArrayList<>();
        if (o.warranty() != null) benefits.add(new Benefit("warranty", o.warranty()));
        benefits.add(new Benefit("flexible_time", null));   // every service is booked by picking a slot
        if (numeric) benefits.add(new Benefit("transparent_price", null));

        boolean here = o.city().equals(selectedCity.slug());
        Order order = here ? new Order(true, null) : new Order(false, "other_city");
        return new Details(o.id(), o.title(), o.description(), o.categoryId() == null ? null : new CategoryRef(o.categoryId(), o.categoryTitle()),
                selectedCity, gallery, o.rating(), o.reviews(), price, List.copyOf(benefits), included, here ? master(id, o.partnerId(), l) : null,
                o.favorite(), order);
    }

    private GalleryImage image(UUID id, String key, String revision, int order) {
        String url = home.imageUrl(key);
        return new GalleryImage(id, url, revision, order, order == 0, url != null);
    }

    /** Recommended master: active, on-shift specialists of the offer's own partner that are linked to the offer, best published rating first. */
    private Master master(UUID offer, UUID partner, String l) {
        String specialty = l.equals("ru") ? "s.specialty_ru" : "coalesce(s.specialty_" + l + ", s.specialty_ru)";
        return jdbc.sql("SELECT s.id, s.name, s.photo_key, " + specialty + ", s.experience_years, s.verified, s.available, rt.rating, coalesce(rt.n, 0)"
                        + " FROM offer_specialist os JOIN specialist s ON s.id = os.specialist_id AND s.active AND s.available AND s.partner_id = :p"
                        + " LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b"
                        + "   JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published"
                        + "   WHERE b.specialist_id = s.id AND b.status = 'completed') rt ON true"
                        + " WHERE os.offer_id = :o AND os.active"
                        + " ORDER BY rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, s.created_at, s.id LIMIT 1")
                .param("o", offer).param("p", partner)
                .query((rs, i) -> new Master(rs.getObject(1, UUID.class), publicName(rs.getString(2)), home.imageUrl(rs.getString(3)), rs.getString(4),
                        (Integer) rs.getObject(5), rs.getBigDecimal(8), rs.getLong(9), rs.getBoolean(6), rs.getBoolean(7)))
                .optional().orElse(null);
    }

    /** "Алмат Сериков" -> "Алмат С.": the surname never leaves the server in full. */
    static String publicName(String full) {
        String[] parts = full.strip().split("\\s+");
        if (parts.length < 2) return parts[0];
        return parts[0] + " " + parts[parts.length - 1].substring(0, parts[parts.length - 1].offsetByCodePoints(0, 1)).toUpperCase() + ".";
    }
}
