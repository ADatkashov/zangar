package com.zangar.homeservices.catalog.infrastructure;

import com.zangar.homeservices.catalog.application.DetailsViews.*;
import com.zangar.homeservices.specialists.domain.PublicName;
import java.math.BigDecimal;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.function.UnaryOperator;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The queries behind the "service details" screen. */
@Repository
public class ServiceDetailsRepository {
    private final JdbcClient jdbc;

    ServiceDetailsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record Offer(UUID id, String title, String description, String city, UUID partnerId, UUID categoryId, String categoryTitle,
                   String imageKey, BigDecimal rating, long reviews, int price, String priceType, String currency, Integer warranty,
                   String included, boolean favorite) {}

    public record GalleryRow(UUID id, String key, String revision, int order) {}

    /** The active offer with its category, published rating and the caller's favourite flag. */
    public Optional<Offer> offer(UUID id, String me, String l) {
        // Language suffixes come from a validated fixed set; the fallbacks keep a service readable while a translation is missing.
        String title = l.equals("ru") ? "o.title" : "coalesce(o.title_" + l + ", o.title)";
        String summary = l.equals("ru") ? "o.summary" : "coalesce(o.summary_" + l + ", o.summary)";
        return jdbc.sql("SELECT o.id, " + title + ", " + summary + ", o.city, o.partner_id, c.id, c.title_" + l + ", o.image_key, rt.rating, coalesce(rt.n, 0),"
                        + " offer_price(o.id, o.price_type, o.price_from), o.price_type, o.currency, o.warranty_months, o.included,"
                        + " EXISTS (SELECT 1 FROM user_favorite f WHERE f.subject = :s AND f.offer_id = o.id)"
                        + " FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id AND c.active"
                        + " LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b"
                        + "   JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published"
                        + "   WHERE b.offer_id = o.id AND b.status = 'completed') rt ON true"
                        + " WHERE o.id = :id AND o.active AND o.moderation_state = 'approved'"
                        + " AND (o.category_id IS NULL OR (c.id IS NOT NULL AND (c.cities IS NULL OR o.city = ANY(c.cities))))")
                .param("s", me).param("id", id)
                .query((rs, i) -> new Offer(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getObject(5, UUID.class),
                        rs.getObject(6, UUID.class), rs.getString(7), rs.getString(8), rs.getBigDecimal(9), rs.getLong(10), rs.getInt(11),
                        rs.getString(12), rs.getString(13).trim(), (Integer) rs.getObject(14), rs.getString(15), rs.getBoolean(16)))
                .optional();
    }

    public Optional<City> activeCity(String selected, String l) {
        return jdbc.sql("SELECT slug, name_" + l + " FROM city WHERE slug = :c AND active").param("c", selected)
                .query((rs, i) -> new City(rs.getString(1), rs.getString(2))).optional();
    }

    /** Available images in display order. */
    public List<GalleryRow> gallery(UUID id) {
        return jdbc.sql("SELECT id, image_key, revision, sort_order FROM service_offer_image WHERE offer_id = :o AND available ORDER BY sort_order, id")
                .param("o", id).query((rs, i) -> new GalleryRow(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getInt(4))).list();
    }

    public List<Work> works(UUID id, String l) {
        return jdbc.sql("SELECT id, " + (l.equals("ru") ? "title_ru" : "coalesce(title_" + l + ", title_ru)")
                        + ", sort_order FROM offer_work WHERE offer_id = :o AND active ORDER BY sort_order, id")
                .param("o", id).query((rs, i) -> new Work(rs.getObject(1, UUID.class), rs.getString(2), rs.getInt(3))).list();
    }

    public boolean contentManaged(UUID id) {
        return jdbc.sql("SELECT content_managed FROM service_offer WHERE id = :o").param("o", id).query(Boolean.class).single();
    }

    /** Recommended master: active, on-shift specialists of the offer's own partner that are linked to the offer, best published rating first. */
    public Master master(UUID offer, UUID partner, String l, UnaryOperator<String> imageUrl) {
        String specialty = l.equals("ru") ? "s.specialty_ru" : "coalesce(s.specialty_" + l + ", s.specialty_ru)";
        return jdbc.sql("SELECT s.id, s.name, s.photo_key, " + specialty + ", s.experience_years, s.verified, s.available, rt.rating, coalesce(rt.n, 0)"
                        + " FROM offer_specialist os JOIN specialist s ON s.id = os.specialist_id AND s.active AND s.available AND s.partner_id = :p"
                        + " LEFT JOIN LATERAL (SELECT round(avg(r.rating), 1) AS rating, count(*) AS n FROM booking_request b"
                        + "   JOIN review r ON r.booking_id = b.id AND r.consumer_subject = b.consumer_subject AND r.published"
                        + "   WHERE b.specialist_id = s.id AND b.status = 'completed') rt ON true"
                        + " WHERE os.offer_id = :o AND os.active"
                        + " ORDER BY rt.rating DESC NULLS LAST, coalesce(rt.n, 0) DESC, s.created_at, s.id LIMIT 1")
                .param("o", offer).param("p", partner)
                .query((rs, i) -> new Master(rs.getObject(1, UUID.class), PublicName.of(rs.getString(2)), imageUrl.apply(rs.getString(3)), rs.getString(4),
                        (Integer) rs.getObject(5), rs.getBigDecimal(8), rs.getLong(9), rs.getBoolean(6), rs.getBoolean(7)))
                .optional().orElse(null);
    }
}
