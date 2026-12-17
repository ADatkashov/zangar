package com.zangar.beauty.catalog;

import com.zangar.beauty.media.PhotoStorage;
import com.zangar.beauty.web.ApiException;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Authenticated Beauty catalog reads. The client never supplies a tenant: partner,
 * city and the final localized strings are resolved from this service's own data.
 */
@RestController
public class CatalogController {
    private static final Set<String> LANGS = Set.of("ru", "kk", "en");
    private static final String CITY = "[a-z][a-z-]{1,39}";
    private static final String ANY_ROLE =
            "hasAnyAuthority('ROLE_consumer','ROLE_business','ROLE_pro','ROLE_control')";

    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    public CatalogController(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    public record CategoryView(UUID id, String code, String title, int sortOrder) {}

    public record ServiceView(
            UUID id,
            UUID partnerId,
            String partnerName,
            String city,
            String addressText,
            BigDecimal latitude,
            BigDecimal longitude,
            String imageUrl,
            UUID categoryId,
            String categoryCode,
            String title,
            String description,
            String priceType,
            int priceFromTenge,
            String currency,
            int durationMinutes,
            int bufferMinutes,
            boolean active) {}

    public record ServicePage(String city, long total, List<ServiceView> items, boolean hasMore) {}

    public static String language(String lang) {
        String value = lang == null ? "ru" : lang;
        if (!LANGS.contains(value)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_language", "Language must be ru, kk or en");
        }
        return value;
    }

    public static String localized(String language, String ru, String kk, String en) {
        if ("en".equals(language) && en != null && !en.isBlank()) return en;
        if ("kk".equals(language) && kk != null && !kk.isBlank()) return kk;
        return ru;
    }

    static String cityOrDefault(String city) {
        if (city == null || city.isBlank()) return "almaty";
        if (!city.matches(CITY)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid city");
        }
        return city;
    }

    public String imageUrl(String key) {
        if (key == null) return null;
        try {
            return storage.viewUrl(key).url();
        } catch (ApiException e) {
            return null;
        }
    }

    public ServiceView mapService(ResultSet rs, String language) throws SQLException {
        return new ServiceView(
                rs.getObject("id", UUID.class),
                rs.getObject("partner_id", UUID.class),
                rs.getString("partner_name"),
                rs.getString("city"),
                rs.getString("address_text"),
                rs.getBigDecimal("latitude"),
                rs.getBigDecimal("longitude"),
                imageUrl(rs.getString("image_key")),
                rs.getObject("category_id", UUID.class),
                rs.getString("category_code"),
                localized(language, rs.getString("title_ru"), rs.getString("title_kk"), rs.getString("title_en")),
                localized(language, rs.getString("description_ru"), rs.getString("description_kk"), rs.getString("description_en")),
                rs.getString("price_type"),
                rs.getInt("price_from_tenge"),
                rs.getString("currency").trim(),
                rs.getInt("duration_minutes"),
                rs.getInt("buffer_minutes"),
                rs.getBoolean("active"));
    }

    public static final String SERVICE_COLUMNS = """
            o.id, o.partner_id, p.name AS partner_name, o.city, p.address_text, p.latitude, p.longitude,
            o.category_id, c.code AS category_code,
            o.title_ru, o.title_kk, o.title_en, o.description_ru, o.description_kk, o.description_en,
            o.price_type, o.price_from_tenge, o.currency, o.duration_minutes, o.buffer_minutes, o.active,
            (SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
             ORDER BY g.sort_order, g.id LIMIT 1) AS image_key
            """;

    @GetMapping("/api/v1/catalog/categories")
    @PreAuthorize(ANY_ROLE)
    @Transactional(readOnly = true)
    List<CategoryView> categories(@RequestParam(defaultValue = "ru") String lang) {
        String language = language(lang);
        return jdbc.sql("""
                        SELECT id, code, title_ru, title_kk, title_en, sort_order
                        FROM service_category
                        WHERE active
                        ORDER BY sort_order, code, id
                        """)
                .query((rs, i) -> new CategoryView(
                        rs.getObject("id", UUID.class),
                        rs.getString("code"),
                        localized(language, rs.getString("title_ru"), rs.getString("title_kk"), rs.getString("title_en")),
                        rs.getInt("sort_order")))
                .list();
    }

    @GetMapping("/api/v1/catalog/services")
    @PreAuthorize(ANY_ROLE)
    @Transactional(readOnly = true)
    ServicePage services(
            @RequestParam(required = false) String city,
            @RequestParam(defaultValue = "ru") String lang,
            @RequestParam(defaultValue = "") String query,
            @RequestParam(required = false) UUID categoryId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        String language = language(lang);
        String citySlug = cityOrDefault(city);
        if (query.length() > 120 || page < 0 || size < 1 || size > 100) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid catalog parameters");
        }
        String where = """
                o.active AND p.active AND o.city = :city
                  AND (CAST(:category AS uuid) IS NULL OR o.category_id = :category)
                  AND (o.category_id IS NULL OR c.active)
                  AND (:query = '' OR strpos(lower(concat_ws(' ', o.title_ru, o.title_kk, o.title_en,
                        o.description_ru, o.description_kk, o.description_en, p.name)), lower(:query)) > 0)
                """;
        String from = "FROM service_offer o JOIN partner p ON p.id = o.partner_id "
                + "LEFT JOIN service_category c ON c.id = o.category_id ";
        long total = jdbc.sql("SELECT count(*) " + from + "WHERE " + where)
                .param("city", citySlug)
                .param("category", categoryId)
                .param("query", query.strip())
                .query(Long.class)
                .single();
        List<ServiceView> fetched = jdbc.sql("SELECT " + SERVICE_COLUMNS + " " + from + "WHERE " + where
                        + " ORDER BY p.name, o.title_ru, o.id LIMIT :limit OFFSET :offset")
                .param("city", citySlug)
                .param("category", categoryId)
                .param("query", query.strip())
                .param("limit", size + 1)
                .param("offset", (long) page * size)
                .query((rs, i) -> mapService(rs, language))
                .list();
        List<ServiceView> items = List.copyOf(fetched.subList(0, Math.min(size, fetched.size())));
        return new ServicePage(citySlug, total, items, fetched.size() > size);
    }

    @GetMapping("/api/v1/catalog/services/{id}")
    @PreAuthorize(ANY_ROLE)
    @Transactional(readOnly = true)
    ServiceView service(@PathVariable UUID id, @RequestParam(defaultValue = "ru") String lang) {
        String language = language(lang);
        return jdbc.sql("SELECT " + SERVICE_COLUMNS + """
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.id = :id AND o.active AND p.active
                          AND (o.category_id IS NULL OR c.active)
                        """)
                .param("id", id)
                .query((rs, i) -> mapService(rs, language))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
    }
}
