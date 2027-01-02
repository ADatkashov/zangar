package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.BrowseViews.*;
import com.zangar.homeservices.catalog.domain.ServiceSort;
import com.zangar.homeservices.specialists.domain.PublicName;
import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The queries of the catalog search tabs. Column suffixes come from a validated language. */
@Repository
public class CatalogBrowseRepository {
    /** The rating of the service {@code o}: published reviews of its completed orders. */
    private static final String SERVICE_RATING = """
            LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b
                JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published
                WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true
            """;
    private final JdbcClient jdbc;

    CatalogBrowseRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean cityActive(String citySlug) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :city AND active)")
                .param("city", citySlug).query(Boolean.class).single();
    }

    public CategoryPage categories(String language, String citySlug, String query, UUID categoryId, int page, int size, UnaryOperator<String> images) {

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
                     OR EXISTS (SELECT 1 FROM service_offer o WHERE o.active AND o.moderation_state = 'approved' AND o.city = :city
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
                        i < size ? images.apply(rs.getString("image_key")) : null, rs.getBigDecimal("rating"),
                        rs.getLong("review_count"), rs.getInt("position"), true)).list();
        return new CategoryPage(citySlug, filters, List.copyOf(categories.subList(0, Math.min(size, categories.size()))),
                categories.size() > size);
    }

    public ServicePage services(String language, String citySlug, ServiceSort sort, String me, String query, UUID categoryId, Integer minPrice, Integer maxPrice, BigDecimal minRating, int page, int size, UnaryOperator<String> images) {
        String title = language.equals("ru") ? "o.title" : "coalesce(o.title_" + language + ", o.title)";
        String summary = language.equals("ru") ? "o.summary" : "coalesce(o.summary_" + language + ", o.summary)";
        String where = """
                o.active AND o.moderation_state = 'approved' AND o.city = :city
                  AND (CAST(:category AS uuid) IS NULL OR o.category_id = :category)
                  AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR :city = ANY(c.cities))))
                  AND (:query = '' OR strpos(lower(concat_ws(' ', o.title, o.title_kk, o.title_en, o.summary, o.summary_kk, o.summary_en)), lower(:query)) > 0)
                  AND (CAST(:minPrice AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) >= :minPrice)
                  AND (CAST(:maxPrice AS integer) IS NULL OR offer_price(o.id, o.price_type, o.price_from) <= :maxPrice)
                """;
        String rated = "  AND (CAST(:minRating AS numeric) IS NULL OR rt.rating >= :minRating)";
        long total = jdbc.sql("SELECT count(*) FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id "
                        + SERVICE_RATING + " WHERE " + where + rated)
                .param("city", citySlug).param("category", categoryId).param("query", query.strip())
                .param("minPrice", minPrice).param("maxPrice", maxPrice).param("minRating", minRating)
                .query(Long.class).single();
        List<ServiceItem> rows = jdbc.sql(serviceRows(sort, title, summary, where, minRating == null ? null : rated))
                .param("s", me).param("city", citySlug).param("category", categoryId).param("query", query.strip())
                .param("minPrice", minPrice).param("maxPrice", maxPrice).param("minRating", minRating)
                .param("limit", size + 1).param("offset", (long) page * size)
                .query((rs, i) -> new ServiceItem(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("summary"),
                        rs.getObject("category_id", UUID.class), rs.getInt("price_from"), rs.getString("price_type"),
                        rs.getString("currency").trim(), i < size ? images.apply(rs.getString("image_key")) : null,
                        rs.getBigDecimal("rating"), rs.getLong("reviews"), rs.getBoolean("favorite"))).list();
        return new ServicePage(citySlug, total, List.copyOf(rows.subList(0, Math.min(size, rows.size()))), rows.size() > size);
    }

    /**
     * One page of services. The inner query ranks every match on the sort keys alone and cuts the page; rating, image,
     * price and favorite are then read for the returned rows only. Both levels order by the same names.
     */
    private static String serviceRows(ServiceSort sort, String title, String summary, String where, String rated) {
        String key = switch (sort) {
            case POPULAR -> "o.featured AS pinned, (SELECT count(*) FROM booking_request b WHERE b.offer_id = o.id "
                    + "AND b.status NOT IN ('declined', 'cancelled')) AS demand";
            case PRICE_ASC, PRICE_DESC -> "offer_price(o.id, o.price_type, o.price_from) AS price";
            case RATING -> "rt.rating, coalesce(rt.n, 0) AS reviews";
        };
        String order = switch (sort) {
            case POPULAR -> "pinned DESC, demand DESC, listed_at, offer_id";
            case PRICE_ASC -> "price, listed_at, offer_id";
            case PRICE_DESC -> "price DESC, listed_at, offer_id";
            case RATING -> "rating DESC NULLS LAST, reviews DESC, listed_at, offer_id";
        };
        // Ratings of all matches are aggregated only when they decide which services make the page.
        String ranking = rated != null || sort == ServiceSort.RATING ? SERVICE_RATING : "";
        String filter = rated == null ? where : where + rated;
        return """
                SELECT o.id, %s AS title, %s AS summary, o.category_id, offer_price(o.id, o.price_type, o.price_from) AS price_from, o.price_type, o.currency,
                       coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
                                 ORDER BY g.sort_order, g.id LIMIT 1), o.image_key) AS image_key,
                       rt.rating, coalesce(rt.n, 0) AS reviews,
                       EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = :s AND f.offer_id = o.id) AS favorite
                FROM (SELECT o.id AS offer_id, o.created_at AS listed_at, %s
                      FROM service_offer o
                      LEFT JOIN service_category c ON c.id = o.category_id
                      %s
                      WHERE %s
                      ORDER BY %s LIMIT :limit OFFSET :offset) ranked
                JOIN service_offer o ON o.id = ranked.offer_id
                %s
                ORDER BY %s
                """.formatted(title, summary, key, ranking, filter, order, SERVICE_RATING, order);
    }

    public MasterPage masters(String language, String citySlug, String query, int page, int size, UnaryOperator<String> images) {
        String specialty = language.equals("ru") ? "s.specialty_ru" : "coalesce(s.specialty_" + language + ", s.specialty_ru)";
        String where = """
                s.active
                  AND EXISTS (SELECT 1 FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                              WHERE o.partner_id = s.partner_id AND o.active AND o.moderation_state = 'approved' AND o.city = :city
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
                .query((rs, i) -> new MasterItem(rs.getObject("id", UUID.class), PublicName.of(rs.getString("name")),
                        i < size ? images.apply(rs.getString("photo_key")) : null, rs.getString("specialty"),
                        rs.getBoolean("verified"), rs.getBigDecimal("rating"), rs.getLong("reviews"),
                        (Integer) rs.getObject("experience_years"), rs.getString("partner_name")))
                .list();
        return new MasterPage(citySlug, total, List.copyOf(rows.subList(0, Math.min(size, rows.size()))), rows.size() > size);
    }

    public CompanyPage companies(String citySlug, String query, int page, int size, UnaryOperator<String> images) {
        String where = """
                EXISTS (SELECT 1 FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.partner_id = p.id AND o.active AND o.moderation_state = 'approved' AND o.city = :city
                          AND (o.category_id IS NULL OR (c.active AND (c.cities IS NULL OR :city = ANY(c.cities)))))
                  AND (:query = '' OR strpos(lower(p.name), lower(:query)) > 0)
                """;
        long total = jdbc.sql("SELECT count(*) FROM partner p WHERE " + where)
                .param("city", citySlug).param("query", query.strip()).query(Long.class).single();
        List<CompanyItem> rows = jdbc.sql("""
                SELECT p.id, p.name,
                       (SELECT count(*) FROM service_offer o WHERE o.partner_id = p.id AND o.active AND o.moderation_state = 'approved' AND o.city = :city) AS services,
                       (SELECT coalesce((SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o2.id AND g.available
                                         ORDER BY g.sort_order, g.id LIMIT 1), o2.image_key)
                        FROM service_offer o2 WHERE o2.partner_id = p.id AND o2.active AND o2.moderation_state = 'approved' AND o2.city = :city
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
                        i < size ? images.apply(rs.getString("image_key")) : null))
                .list();
        return new CompanyPage(citySlug, total, List.copyOf(rows.subList(0, Math.min(size, rows.size()))), rows.size() > size);
    }
}
