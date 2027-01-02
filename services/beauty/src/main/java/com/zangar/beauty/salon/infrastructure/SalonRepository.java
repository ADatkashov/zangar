package com.zangar.beauty.salon.infrastructure;

import com.zangar.beauty.appointment.domain.SalonDay;
import com.zangar.beauty.media.domain.PhotoStorage;
import com.zangar.beauty.salon.domain.SalonCard;
import com.zangar.beauty.salon.domain.SalonDetail;
import com.zangar.beauty.salon.domain.SalonMatch;
import com.zangar.beauty.salon.domain.SalonSearch;
import java.sql.Array;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.ZoneId;
import java.util.Arrays;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Function;
import java.util.stream.Collectors;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Public salon search and cards: active salons with at least one bookable service. */
@Repository
public class SalonRepository {
    /** Upper bound of one search before paging; a city has far fewer salons. */
    private static final int MAX_MATCHES = 1000;

    private static final String BOOKABLE = "o.active AND o.suspended_at IS NULL AND (o.category_id IS NULL OR c.active)";

    private static final String SEARCH = """
            WITH offers AS (
              SELECT o.partner_id, min(o.duration_minutes + o.buffer_minutes) AS shortest
              FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
              WHERE %1$s AND (CAST(:category AS uuid) IS NULL OR o.category_id = :category)
              GROUP BY o.partner_id
            ), ratings AS (
              SELECT a.partner_id, avg(r.rating) AS average, count(*) AS total
              FROM review r JOIN appointment_request a ON a.id = r.appointment_id
              WHERE r.published GROUP BY a.partner_id
            ), found AS (
              SELECT p.id, p.name, p.timezone, offers.shortest, ratings.average, coalesce(ratings.total, 0) AS total,
                CASE WHEN CAST(:lat AS double precision) IS NULL OR p.latitude IS NULL THEN NULL ELSE
                  round(12742000 * asin(least(1, sqrt(
                    power(sin(radians(p.latitude::double precision - :lat) / 2), 2)
                    + cos(radians(:lat)) * cos(radians(p.latitude::double precision))
                      * power(sin(radians(p.longitude::double precision - :lon) / 2), 2)))))::integer END AS distance
              FROM partner p
              JOIN offers ON offers.partner_id = p.id
              LEFT JOIN ratings ON ratings.partner_id = p.id
              WHERE p.active AND p.suspended_at IS NULL AND p.city = :city
                AND (:query = '' OR strpos(lower(p.name), lower(:query)) > 0
                  OR EXISTS (SELECT 1 FROM specialist s WHERE s.partner_id = p.id AND s.active AND NOT s.restricted
                             AND strpos(lower(s.name), lower(:query)) > 0)
                  OR EXISTS (SELECT 1 FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                             WHERE o.partner_id = p.id AND %1$s
                             AND strpos(lower(concat_ws(' ', o.title_ru, o.title_kk, o.title_en)), lower(:query)) > 0))
            )
            SELECT id, timezone, shortest, distance FROM found
            ORDER BY %2$s, name, id LIMIT :limit
            """;

    private static final Map<String, String> ORDERS = Map.of(
            "rating", "average DESC NULLS LAST, total DESC",
            "name", "name",
            "distance", "distance ASC NULLS LAST");

    private static final String CARDS = """
            SELECT p.id, p.name, p.city, p.address_text, p.latitude, p.longitude, p.logo_key,
              (SELECT g.image_key FROM service_offer_image g JOIN service_offer o ON o.id = g.offer_id
                 LEFT JOIN service_category c ON c.id = o.category_id
                 WHERE o.partner_id = p.id AND g.available AND %1$s ORDER BY o.created_at, g.sort_order, g.id LIMIT 1) AS photo_key,
              (SELECT round(avg(r.rating), 2) FROM review r JOIN appointment_request a ON a.id = r.appointment_id
                 WHERE a.partner_id = p.id AND r.published) AS rating_average,
              (SELECT count(*) FROM review r JOIN appointment_request a ON a.id = r.appointment_id
                 WHERE a.partner_id = p.id AND r.published) AS rating_count,
              (SELECT min(o.price_from_tenge) FROM service_offer o LEFT JOIN service_category c ON c.id = o.category_id
                 WHERE o.partner_id = p.id AND %1$s) AS min_price,
              ARRAY(SELECT DISTINCT c.code FROM service_offer o JOIN service_category c ON c.id = o.category_id
                 WHERE o.partner_id = p.id AND %1$s ORDER BY c.code) AS category_codes,
              today.weekday AS today_weekday, today.start_time AS today_start, today.end_time AS today_end
            FROM partner p
            LEFT JOIN partner_schedule today ON today.partner_id = p.id
              AND today.weekday = extract(isodow FROM now() AT TIME ZONE p.timezone)
            WHERE p.active AND p.suspended_at IS NULL AND p.id IN (:ids)
            """.formatted(BOOKABLE);

    private final JdbcClient jdbc;
    private final PhotoStorage storage;

    SalonRepository(JdbcClient jdbc, PhotoStorage storage) {
        this.jdbc = jdbc;
        this.storage = storage;
    }

    public List<SalonMatch> search(SalonSearch search) {
        return jdbc.sql(SEARCH.formatted(BOOKABLE, ORDERS.get(search.sort())))
                .param("category", search.categoryId())
                .param("city", search.city())
                .param("query", search.query())
                .param("lat", search.latitude() == null ? null : search.latitude().doubleValue())
                .param("lon", search.longitude() == null ? null : search.longitude().doubleValue())
                .param("limit", MAX_MATCHES)
                .query((rs, i) -> new SalonMatch(
                        new SalonDay(rs.getObject("id", UUID.class), ZoneId.of(rs.getString("timezone")), rs.getInt("shortest")),
                        rs.getObject("distance", Integer.class)))
                .list();
    }

    /** Cards of the active salons among the ids, in the order of the ids. */
    public List<SalonCard> cards(List<UUID> ids) {
        if (ids.isEmpty()) return List.of();
        Map<UUID, SalonCard> found = jdbc.sql(CARDS)
                .param("ids", ids)
                .query((rs, i) -> card(rs))
                .list().stream()
                .collect(Collectors.toMap(SalonCard::id, Function.identity()));
        return ids.stream().filter(found::containsKey).map(found::get).toList();
    }

    private SalonCard card(ResultSet rs) throws SQLException {
        Array codes = rs.getArray("category_codes");
        return new SalonCard(
                rs.getObject("id", UUID.class),
                rs.getString("name"),
                rs.getString("city"),
                rs.getString("address_text"),
                rs.getBigDecimal("latitude"),
                rs.getBigDecimal("longitude"),
                storage.viewUrlOrNull(rs.getString("logo_key")),
                storage.viewUrlOrNull(rs.getString("photo_key")),
                rs.getBigDecimal("rating_average"),
                rs.getInt("rating_count"),
                rs.getObject("min_price", Integer.class),
                Arrays.asList((String[]) codes.getArray()),
                null,
                rs.getTime("today_start") == null ? null : new SalonDetail.Hours(rs.getInt("today_weekday"),
                        rs.getTime("today_start").toLocalTime(), rs.getTime("today_end").toLocalTime()));
    }
}
