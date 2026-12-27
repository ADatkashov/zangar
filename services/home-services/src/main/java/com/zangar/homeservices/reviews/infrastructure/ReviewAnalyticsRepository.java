package com.zangar.homeservices.reviews.infrastructure;

import com.zangar.homeservices.reviews.application.ControlReviewDtos.*;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Aggregates over published reviews. */
@Repository
public class ReviewAnalyticsRepository {
    private static final String SCOPE = """
            FROM review rv JOIN booking_request b ON b.id = rv.booking_id JOIN service_offer o ON o.id = b.offer_id
            WHERE rv.published AND rv.created_at >= :from AND rv.created_at < :to
              AND (CAST(:city AS text) IS NULL OR o.city = :city) AND (CAST(:cat AS uuid) IS NULL OR o.category_id = :cat)""";

    private final JdbcClient jdbc;

    ReviewAnalyticsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** The parameters are already validated: {@code span} is positive and at most a year. */
    public Analytics analytics(OffsetDateTime start, OffsetDateTime end, Duration span, String cityParam, UUID categoryId,
                               int minReviews, int topLimit) {
        var cur = scope(start, end, cityParam, categoryId);
        var prev = scope(start.minus(span), start, cityParam, categoryId);
        var totals = jdbc.sql("SELECT count(*), round(avg(rv.rating), 2), count(*) FILTER (WHERE rv.rating >= 4), count(*) FILTER (WHERE rv.rating = 3), "
                        + "count(*) FILTER (WHERE rv.rating <= 2), count(*) FILTER (WHERE EXISTS (SELECT 1 FROM dispute d WHERE d.booking_id = b.id)) " + SCOPE)
                .params(cur).query((rs, n) -> new Object[]{rs.getLong(1), rs.getBigDecimal(2), rs.getLong(3), rs.getLong(4), rs.getLong(5), rs.getLong(6)}).single();
        BigDecimal previous = jdbc.sql("SELECT round(avg(rv.rating), 2) " + SCOPE).params(prev).query(BigDecimal.class).optional().orElse(null);
        BigDecimal average = (BigDecimal) totals[1];
        boolean daily = span.toDays() <= 45;
        return new Analytics(start, end, (Long) totals[0], average, previous,
                average == null || previous == null ? null : average.subtract(previous), (Long) totals[2], (Long) totals[3],
                (Long) totals[4], (Long) totals[5], daily ? "day" : "week", distribution(cur), timeline(cur, daily),
                top(cur, minReviews, topLimit), categories(cur, prev), moderation());
    }

    private Map<String, Object> scope(OffsetDateTime from, OffsetDateTime to, String city, UUID cat) {
        Map<String, Object> m = new HashMap<>();
        m.put("from", from);
        m.put("to", to);
        m.put("city", city);
        m.put("cat", cat);
        return m;
    }

    private List<Distribution> distribution(Map<String, Object> p) {
        Map<Integer, Long> counts = new HashMap<>();
        jdbc.sql("SELECT rv.rating, count(*) " + SCOPE + " GROUP BY rv.rating").params(p)
                .query((rs, n) -> counts.put(rs.getInt(1), rs.getLong(2))).list();
        return List.of(5, 4, 3, 2, 1).stream().map(s -> new Distribution(s, counts.getOrDefault(s, 0L))).toList();
    }

    private List<TimelinePoint> timeline(Map<String, Object> p, boolean daily) {
        return jdbc.sql("SELECT date_trunc('" + (daily ? "day" : "week") + "', rv.created_at AT TIME ZONE 'Asia/Almaty')::date AS d, "
                        + "round(avg(rv.rating), 2), count(*) " + SCOPE + " GROUP BY d ORDER BY d").params(p)
                .query((rs, n) -> new TimelinePoint(rs.getObject(1, LocalDate.class), rs.getBigDecimal(2), rs.getLong(3))).list();
    }

    private List<TopSpecialist> top(Map<String, Object> p, int min, int limit) {
        Map<String, Object> q = new HashMap<>(p);
        q.put("min", min);
        q.put("lim", limit);
        return jdbc.sql("SELECT s.id, s.name, s.specialty_ru, round(avg(rv.rating), 2), count(*) " + SCOPE.replace("WHERE rv.published",
                        "JOIN specialist s ON s.id = b.specialist_id WHERE rv.published")
                        + " GROUP BY s.id HAVING count(*) >= :min ORDER BY avg(rv.rating) DESC, count(*) DESC, s.id LIMIT :lim").params(q)
                .query((rs, n) -> new TopSpecialist(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getBigDecimal(4), rs.getLong(5))).list();
    }

    private List<CategoryRating> categories(Map<String, Object> cur, Map<String, Object> prev) {
        String sql = "SELECT o.category_id, round(avg(rv.rating), 2), count(*) " + SCOPE + " GROUP BY o.category_id";
        Map<UUID, BigDecimal> before = new HashMap<>();
        jdbc.sql(sql).params(prev).query((rs, n) -> before.put(rs.getObject(1, UUID.class), rs.getBigDecimal(2))).list();
        return jdbc.sql("SELECT x.cid, c.title_ru, c.title_kk, c.title_en, x.avg, x.cnt FROM (" + sql.replace("o.category_id,", "o.category_id AS cid,")
                        .replace("round(avg(rv.rating), 2), count(*)", "round(avg(rv.rating), 2) AS avg, count(*) AS cnt")
                        + ") x LEFT JOIN service_category c ON c.id = x.cid ORDER BY x.cnt DESC, x.cid LIMIT 20").params(cur)
                .query((rs, n) -> {
                    UUID id = rs.getObject(1, UUID.class);
                    BigDecimal avg = rs.getBigDecimal(5);
                    BigDecimal old = before.get(id);
                    return new CategoryRating(id, rs.getString(2), rs.getString(3), rs.getString(4), avg, rs.getLong(6),
                            old == null ? null : avg.subtract(old));
                }).list();
    }

    private ModerationCounts moderation() {
        return jdbc.sql("""
                SELECT count(*) FILTER (WHERE published),
                       count(*) FILTER (WHERE NOT published AND EXISTS (SELECT 1 FROM review_moderation_event e WHERE e.review_id = r.id)),
                       count(*) FILTER (WHERE NOT published AND NOT EXISTS (SELECT 1 FROM review_moderation_event e WHERE e.review_id = r.id))
                FROM review r""").query((rs, n) -> new ModerationCounts(rs.getLong(1), rs.getLong(2), rs.getLong(3))).single();
    }
}
