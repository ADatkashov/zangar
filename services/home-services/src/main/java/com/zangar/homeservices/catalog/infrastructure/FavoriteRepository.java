package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.BrowseViews.ServiceItem;
import java.util.List;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The customer's favourite services. */
@Repository
public class FavoriteRepository {
    private final JdbcClient jdbc;

    FavoriteRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public List<ServiceItem> favorites(String subject, String language, UnaryOperator<String> imageUrl) {
        String title = language.equals("ru") ? "o.title" : "coalesce(o.title_" + language + ", o.title)";
        String summary = language.equals("ru") ? "o.summary" : "coalesce(o.summary_" + language + ", o.summary)";
        return jdbc.sql("""
                SELECT o.id, %s AS title, %s AS summary, o.category_id, offer_price(o.id, o.price_type, o.price_from) AS price_from, o.price_type, o.currency,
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
                .param("s", subject)
                .query((rs, i) -> new ServiceItem(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("summary"),
                        rs.getObject("category_id", UUID.class), rs.getInt("price_from"), rs.getString("price_type"),
                        rs.getString("currency").trim(), imageUrl.apply(rs.getString("image_key")),
                        rs.getBigDecimal("rating"), rs.getLong("reviews"), true)).list();
    }

    public boolean offerActive(UUID serviceId) {
        return jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :id AND active").param("id", serviceId).query(Long.class).single() > 0;
    }

    public void add(String subject, UUID serviceId) {
        jdbc.sql("INSERT INTO user_favorite(subject, offer_id) VALUES (:s, :o) ON CONFLICT DO NOTHING").param("s", subject).param("o", serviceId).update();
    }

    public void remove(String subject, UUID serviceId) {
        jdbc.sql("DELETE FROM user_favorite WHERE subject = :s AND offer_id = :o").param("s", subject).param("o", serviceId).update();
    }
}
