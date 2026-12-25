package com.zangar.homeservices.reviews.application;

import com.zangar.homeservices.reviews.application.ControlReviewDtos.*;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlQuery;
import java.math.BigDecimal;
import java.time.Duration;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Review complaints, reply threads and rating analytics for Control. Consumer identity never leaves Keycloak. */
@Service
public class ControlReviewService {
    private static final String COMPLAINT_SELECT = """
            SELECT c.id, c.seq, c.review_id, b.id, b.order_number, r.rating, left(r.comment, 160), r.published, p.id, p.name,
                   c.reason, c.priority, c.comment, c.status, c.resolution, c.created_at, c.decided_at
            FROM review_complaint c
            JOIN review r ON r.id = c.review_id
            JOIN booking_request b ON b.id = r.booking_id
            JOIN partner p ON p.id = c.partner_id""";

    private static final String SCOPE = """
            FROM review rv JOIN booking_request b ON b.id = rv.booking_id JOIN service_offer o ON o.id = b.offer_id
            WHERE rv.published AND rv.created_at >= :from AND rv.created_at < :to
              AND (CAST(:city AS text) IS NULL OR o.city = :city) AND (CAST(:cat AS uuid) IS NULL OR o.category_id = :cat)""";

    private static final Map<String, String> PRIORITY = Map.of("inaccurate", "high", "abusive", "high", "extortion", "high",
            "not_real", "medium", "other", "medium", "not_order", "low");

    private final JdbcClient jdbc;

    public ControlReviewService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static ApiException notFound(String code) {
        return new ApiException(HttpStatus.NOT_FOUND, code, "Not found");
    }

    private Complaint complaint(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new Complaint(rs.getObject(1, UUID.class), String.format("C-%06d", rs.getLong(2)), rs.getObject(3, UUID.class),
                rs.getObject(4, UUID.class), rs.getString(5), rs.getInt(6), rs.getString(7), rs.getBoolean(8),
                rs.getObject(9, UUID.class), rs.getString(10), rs.getString(11), rs.getString(12), rs.getString(13),
                rs.getString(14), rs.getString(15), rs.getObject(16, OffsetDateTime.class), rs.getObject(17, OffsetDateTime.class));
    }

    /** Business side: one open complaint per review, only for an order of the caller's own partner. */
    @Transactional
    public Complaint file(UUID partnerId, String subject, UUID reviewId, ComplaintInput in) {
        boolean own = jdbc.sql("SELECT count(*) FROM review r JOIN booking_request b ON b.id = r.booking_id WHERE r.id = :r AND b.partner_id = :p")
                .param("r", reviewId).param("p", partnerId).query(Long.class).single() > 0;
        if (!own) {
            throw notFound("review_not_found");
        }
        UUID id = UUID.randomUUID();
        try {
            jdbc.sql("""
                    INSERT INTO review_complaint(id, review_id, partner_id, reporter_subject, reason, priority, comment)
                    VALUES (:id, :r, :p, :s, :reason, :prio, nullif(btrim(CAST(:c AS text)), ''))""")
                    .param("id", id).param("r", reviewId).param("p", partnerId).param("s", subject).param("reason", in.reason())
                    .param("prio", PRIORITY.get(in.reason())).param("c", in.comment()).update();
        } catch (DuplicateKeyException open) {
            throw new ApiException(HttpStatus.CONFLICT, "complaint_open", "An open complaint already exists for this review");
        }
        return jdbc.sql(COMPLAINT_SELECT + " WHERE c.id = :id").param("id", id).query(this::complaint).single();
    }

    @Transactional(readOnly = true)
    public ComplaintPage complaints(String status, String reason, String priority, String q, OffsetDateTime from, OffsetDateTime to,
                             int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        require(status, Set.of("new", "in_work", "resolved", "rejected"));
        require(reason, PRIORITY.keySet());
        require(priority, Set.of("high", "medium", "low"));
        String where = " " + """
                 WHERE (CAST(:st AS text) IS NULL OR c.status = :st) AND (CAST(:rs AS text) IS NULL OR c.reason = :rs)
                   AND (CAST(:pr AS text) IS NULL OR c.priority = :pr)
                   AND (CAST(:from AS timestamptz) IS NULL OR c.created_at >= :from)
                   AND (CAST(:to AS timestamptz) IS NULL OR c.created_at < :to)
                   AND (:q = '' OR strpos(lower(concat_ws(' ', r.comment, b.order_number, p.name, c.comment)), lower(:q)) > 0)""";
        String text = ControlQuery.text(q);
        var items = jdbc.sql(COMPLAINT_SELECT + where + " ORDER BY c.created_at DESC, c.id DESC LIMIT :limit OFFSET :offset")
                .param("st", blank(status)).param("rs", blank(reason)).param("pr", blank(priority)).param("from", from)
                .param("to", to).param("q", text).param("limit", limit).param("offset", offset).query(this::complaint).list();
        long total = jdbc.sql("SELECT count(*) FROM review_complaint c JOIN review r ON r.id = c.review_id "
                        + "JOIN booking_request b ON b.id = r.booking_id JOIN partner p ON p.id = c.partner_id" + where)
                .param("st", blank(status)).param("rs", blank(reason)).param("pr", blank(priority)).param("from", from)
                .param("to", to).param("q", text).query(Long.class).single();
        ComplaintCounts counts = jdbc.sql("""
                SELECT count(*) FILTER (WHERE status = 'new'), count(*) FILTER (WHERE status = 'in_work'),
                       count(*) FILTER (WHERE status = 'resolved'), count(*) FILTER (WHERE status = 'rejected')
                FROM review_complaint""")
                .query((rs, n) -> new ComplaintCounts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
        return new ComplaintPage(total, counts, items);
    }

    private static String blank(String v) {
        return v == null || v.isEmpty() ? null : v;
    }

    private static void require(String value, Set<String> allowed) {
        if (value != null && !value.isEmpty() && !allowed.contains(value)) {
            throw ControlQuery.invalid("Unknown filter value");
        }
    }

    @Transactional
    public Complaint decide(Jwt actor, UUID id, ComplaintDecision in) {
        var cur = jdbc.sql("SELECT status, review_id, seq FROM review_complaint WHERE id = :id FOR UPDATE").param("id", id)
                .query((rs, n) -> new Object[]{rs.getString(1), rs.getObject(2, UUID.class), rs.getLong(3)}).optional()
                .orElseThrow(() -> notFound("complaint_not_found"));
        String status = (String) cur[0];
        String note = ControlQuery.blankToNull(in.resolution());
        boolean hide = Boolean.TRUE.equals(in.hideReview());
        if (hide && !"resolved".equals(in.decision())) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "hide_needs_resolution", "A review is hidden only when the complaint is resolved");
        }
        if (!status.equals(in.decision())) {
            if ("resolved".equals(status) || "rejected".equals(status)) {
                throw new ApiException(HttpStatus.CONFLICT, "complaint_decided", "The complaint is already decided");
            }
            if (!"in_work".equals(in.decision()) && note == null) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "resolution_required", "A decision needs a resolution text");
            }
            boolean decided = !"in_work".equals(in.decision());
            jdbc.sql("""
                    UPDATE review_complaint SET status = :st, resolution = coalesce(:res, resolution),
                        decided_by = CASE WHEN :d THEN :actor ELSE decided_by END,
                        decided_at = CASE WHEN :d THEN current_timestamp ELSE decided_at END WHERE id = :id""")
                    .param("id", id).param("st", in.decision()).param("res", note).param("d", decided)
                    .param("actor", actor.getSubject()).update();
            if (hide) {
                hideReview(actor, (UUID) cur[1], String.format("complaint C-%06d", (Long) cur[2]));
            }
            ControlAudit.record(jdbc, actor, "review_complaint." + in.decision(), id);
        }
        return jdbc.sql(COMPLAINT_SELECT + " WHERE c.id = :id").param("id", id).query(this::complaint).single();
    }

    private void hideReview(Jwt actor, UUID review, String reason) {
        if (jdbc.sql("UPDATE review SET published = false WHERE id = :id AND published").param("id", review).update() > 0) {
            jdbc.sql("INSERT INTO review_moderation_event (review_id, actor_subject, published, reason) VALUES (:id, :a, false, :r)")
                    .param("id", review).param("a", actor.getSubject()).param("r", reason).update();
        }
    }

    @Transactional(readOnly = true)
    public List<Reply> replies(UUID reviewId) {
        requireReview(reviewId);
        return jdbc.sql("SELECT id, author_role, body, created_at FROM review_reply WHERE review_id = :r ORDER BY created_at, id LIMIT 200")
                .param("r", reviewId).query((rs, n) -> new Reply(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getObject(4, OffsetDateTime.class))).list();
    }

    @Transactional
    public Reply reply(Jwt actor, UUID reviewId, String body) {
        requireReview(reviewId);
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO review_reply(id, review_id, author_role, author_subject, body) VALUES (:id, :r, 'control', :a, :b)")
                .param("id", id).param("r", reviewId).param("a", actor.getSubject()).param("b", body.strip()).update();
        ControlAudit.record(jdbc, actor, "review.reply", id);
        return jdbc.sql("SELECT id, author_role, body, created_at FROM review_reply WHERE id = :id").param("id", id)
                .query((rs, n) -> new Reply(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getObject(4, OffsetDateTime.class))).single();
    }

    private void requireReview(UUID id) {
        if (jdbc.sql("SELECT count(*) FROM review WHERE id = :id").param("id", id).query(Long.class).single() == 0) {
            throw notFound("review_not_found");
        }
    }

    @Transactional(readOnly = true)
    public Analytics analytics(OffsetDateTime from, OffsetDateTime to, String city, UUID categoryId, int minReviews, int topLimit) {
        OffsetDateTime end = to == null ? OffsetDateTime.now() : to;
        OffsetDateTime start = from == null ? end.minusDays(30) : from;
        Duration span = Duration.between(start, end);
        if (span.isNegative() || span.isZero() || span.toDays() > 366 || minReviews < 1 || minReviews > 1000 || topLimit < 1 || topLimit > 20) {
            throw ControlQuery.invalid("Invalid analytics parameters");
        }
        String cityParam = ControlQuery.blankToNull(city);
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
