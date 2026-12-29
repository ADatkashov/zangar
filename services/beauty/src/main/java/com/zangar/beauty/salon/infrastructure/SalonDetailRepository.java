package com.zangar.beauty.salon.infrastructure;

import java.math.BigDecimal;
import java.util.HashMap;
import java.util.Map;
import static com.zangar.beauty.catalog.domain.Languages.localized;

import com.zangar.beauty.media.domain.PhotoStorage;
import com.zangar.beauty.salon.domain.PublicReview;
import com.zangar.beauty.salon.domain.SalonDetail;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Public content of one salon. */
@Repository
public class SalonDetailRepository {
    private static final int MAX_GALLERY = 30;

    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    SalonDetailRepository(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    /** Time zone of an active salon; empty when the salon is not public. */
    public Optional<String> timezone(UUID partnerId) {
        return jdbc.sql("SELECT timezone FROM partner WHERE id = :id AND active AND suspended_at IS NULL")
                .param("id", partnerId)
                .query(String.class)
                .optional();
    }

    public List<SalonDetail.Hours> hours(UUID partnerId) {
        return jdbc.sql("SELECT weekday, start_time, end_time FROM partner_schedule WHERE partner_id = :partner ORDER BY weekday")
                .param("partner", partnerId)
                .query((rs, i) -> new SalonDetail.Hours(rs.getInt("weekday"),
                        rs.getTime("start_time").toLocalTime(), rs.getTime("end_time").toLocalTime()))
                .list();
    }

    public List<String> gallery(UUID partnerId) {
        return jdbc.sql("""
                        SELECT g.image_key FROM service_offer_image g
                        JOIN service_offer o ON o.id = g.offer_id
                        LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.partner_id = :partner AND g.available AND o.active AND o.suspended_at IS NULL AND (o.category_id IS NULL OR c.active)
                        ORDER BY o.created_at, g.sort_order, g.id LIMIT :limit
                        """)
                .param("partner", partnerId)
                .param("limit", MAX_GALLERY)
                .query(String.class)
                .list().stream()
                .map(storage::viewUrlOrNull)
                .filter(Objects::nonNull)
                .toList();
    }

    public List<SalonDetail.Offer> services(UUID partnerId, String language) {
        return jdbc.sql("""
                        SELECT o.id, o.category_id, c.code, o.title_ru, o.title_kk, o.title_en,
                               o.description_ru, o.description_kk, o.description_en, o.price_type, o.price_from_tenge,
                               o.currency, o.duration_minutes, o.buffer_minutes,
                               (SELECT g.image_key FROM service_offer_image g WHERE g.offer_id = o.id AND g.available
                                ORDER BY g.sort_order, g.id LIMIT 1) AS image_key
                        FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                        WHERE o.partner_id = :partner AND o.active AND o.suspended_at IS NULL AND (o.category_id IS NULL OR c.active)
                        ORDER BY c.sort_order NULLS LAST, o.title_ru, o.id
                        """)
                .param("partner", partnerId)
                .query((rs, i) -> new SalonDetail.Offer(
                        rs.getObject("id", UUID.class),
                        rs.getObject("category_id", UUID.class),
                        rs.getString("code"),
                        localized(language, rs.getString("title_ru"), rs.getString("title_kk"), rs.getString("title_en")),
                        localized(language, rs.getString("description_ru"), rs.getString("description_kk"), rs.getString("description_en")),
                        rs.getString("price_type"),
                        rs.getInt("price_from_tenge"),
                        rs.getString("currency").trim(),
                        rs.getInt("duration_minutes"),
                        rs.getInt("buffer_minutes"),
                        storage.viewUrlOrNull(rs.getString("image_key"))))
                .list();
    }

    public List<SalonDetail.Master> masters(UUID partnerId) {
        return jdbc.sql("""
                        SELECT id, name, photo_key FROM specialist
                        WHERE partner_id = :partner AND active AND available AND NOT restricted ORDER BY name, id
                        """)
                .param("partner", partnerId)
                .query((rs, i) -> new SalonDetail.Master(rs.getObject("id", UUID.class), rs.getString("name"),
                        storage.viewUrlOrNull(rs.getString("photo_key"))))
                .list();
    }

    public record MasterRating(BigDecimal average, int count) {}

    /** Published ratings per master; masters without one are absent. */
    public Map<UUID, MasterRating> masterRatings(UUID partnerId) {
        Map<UUID, MasterRating> ratings = new HashMap<>();
        jdbc.sql("""
                        SELECT a.specialist_id, round(avg(r.rating), 2) AS average, count(*) AS total
                        FROM review r JOIN appointment_request a ON a.id = r.appointment_id
                        WHERE a.partner_id = :partner AND r.published AND a.specialist_id IS NOT NULL
                        GROUP BY a.specialist_id
                        """)
                .param("partner", partnerId)
                .query((rs, i) -> ratings.put(rs.getObject("specialist_id", UUID.class),
                        new MasterRating(rs.getBigDecimal("average"), rs.getInt("total"))))
                .list();
        return ratings;
    }

    public List<PublicReview> reviews(UUID partnerId, String language, ZoneId zone, int limit, long offset) {
        return jdbc.sql("""
                        SELECT r.id, r.rating, r.punctual, r.quality, r.tidy, r.comment, r.created_at,
                               a.service_title_ru, a.service_title_kk, a.service_title_en, sp.name AS specialist_name
                        FROM review r
                        JOIN appointment_request a ON a.id = r.appointment_id
                        LEFT JOIN specialist sp ON sp.id = a.specialist_id
                        WHERE a.partner_id = :partner AND r.published
                        ORDER BY r.created_at DESC, r.id LIMIT :limit OFFSET :offset
                        """)
                .param("partner", partnerId)
                .param("limit", limit)
                .param("offset", offset)
                .query((rs, i) -> new PublicReview(
                        rs.getObject("id", UUID.class),
                        rs.getInt("rating"),
                        rs.getObject("punctual", Boolean.class),
                        rs.getObject("quality", Boolean.class),
                        rs.getObject("tidy", Boolean.class),
                        rs.getString("comment"),
                        localized(language, rs.getString("service_title_ru"), rs.getString("service_title_kk"), rs.getString("service_title_en")),
                        rs.getString("specialist_name"),
                        rs.getObject("created_at", OffsetDateTime.class).atZoneSameInstant(zone).toLocalDate()))
                .list();
    }
}
