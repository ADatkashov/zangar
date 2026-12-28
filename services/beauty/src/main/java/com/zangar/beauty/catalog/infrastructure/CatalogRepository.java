package com.zangar.beauty.catalog.infrastructure;

import static com.zangar.beauty.catalog.domain.Languages.localized;

import com.zangar.beauty.catalog.domain.CategoryView;
import com.zangar.beauty.catalog.domain.ServiceView;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Public catalog reads: only active offers of active partners in active categories. */
@Repository
public class CatalogRepository {
    private final JdbcClient jdbc;
    private final ServiceViewRows rows;

    CatalogRepository(JdbcClient jdbc, ServiceViewRows rows) {
        this.jdbc = jdbc;
        this.rows = rows;
    }

    public List<CategoryView> categories(String language) {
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

    private static final String SEARCH_WHERE = """
            o.active AND p.active AND o.suspended_at IS NULL AND p.suspended_at IS NULL
              AND o.city = :city
              AND (CAST(:category AS uuid) IS NULL OR o.category_id = :category)
              AND (o.category_id IS NULL OR c.active)
              AND (:query = '' OR strpos(lower(concat_ws(' ', o.title_ru, o.title_kk, o.title_en,
                    o.description_ru, o.description_kk, o.description_en, p.name)), lower(:query)) > 0)
            """;
    private static final String SEARCH_FROM = "FROM service_offer o JOIN partner p ON p.id = o.partner_id "
            + "LEFT JOIN service_category c ON c.id = o.category_id ";

    public long count(String city, UUID categoryId, String query) {
        return jdbc.sql("SELECT count(*) " + SEARCH_FROM + "WHERE " + SEARCH_WHERE)
                .param("city", city)
                .param("category", categoryId)
                .param("query", query)
                .query(Long.class)
                .single();
    }

    public List<ServiceView> search(String city, UUID categoryId, String query, int limit, long offset, String language) {
        return jdbc.sql("SELECT " + ServiceViewRows.SERVICE_COLUMNS + " " + SEARCH_FROM + "WHERE " + SEARCH_WHERE
                        + " ORDER BY p.name, o.title_ru, o.id LIMIT :limit OFFSET :offset")
                .param("city", city)
                .param("category", categoryId)
                .param("query", query)
                .param("limit", limit)
                .param("offset", offset)
                .query((rs, i) -> rows.map(rs, language))
                .list();
    }

    public Optional<ServiceView> findPublished(UUID id, String language) {
        return jdbc.sql("SELECT " + ServiceViewRows.SERVICE_COLUMNS + """
                        FROM service_offer o
                        JOIN partner p ON p.id = o.partner_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.id = :id AND o.active AND p.active AND o.suspended_at IS NULL AND p.suspended_at IS NULL
                          AND (o.category_id IS NULL OR c.active)
                        """)
                .param("id", id)
                .query((rs, i) -> rows.map(rs, language))
                .optional();
    }
}
