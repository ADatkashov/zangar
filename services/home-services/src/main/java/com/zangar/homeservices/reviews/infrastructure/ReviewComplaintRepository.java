package com.zangar.homeservices.reviews.infrastructure;

import com.zangar.homeservices.reviews.application.ControlReviewDtos.*;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import static com.zangar.homeservices.shared.Texts.blankToNull;

/** Review complaints and reply threads. */
@Repository
public class ReviewComplaintRepository {
    private static final String COMPLAINT_SELECT = """
            SELECT c.id, c.seq, c.review_id, b.id, b.order_number, r.rating, left(r.comment, 160), r.published, p.id, p.name,
                   c.reason, c.priority, c.comment, c.status, c.resolution, c.created_at, c.decided_at
            FROM review_complaint c
            JOIN review r ON r.id = c.review_id
            JOIN booking_request b ON b.id = r.booking_id
            JOIN partner p ON p.id = c.partner_id""";

    private final JdbcClient jdbc;

    ReviewComplaintRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private Complaint complaint(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new Complaint(rs.getObject(1, UUID.class), String.format("C-%06d", rs.getLong(2)), rs.getObject(3, UUID.class),
                rs.getObject(4, UUID.class), rs.getString(5), rs.getInt(6), rs.getString(7), rs.getBoolean(8),
                rs.getObject(9, UUID.class), rs.getString(10), rs.getString(11), rs.getString(12), rs.getString(13),
                rs.getString(14), rs.getString(15), rs.getObject(16, OffsetDateTime.class), rs.getObject(17, OffsetDateTime.class));
    }

    public record Current(String status, UUID reviewId, long seq) {}

    public boolean reviewBelongsTo(UUID reviewId, UUID partnerId) {
        return jdbc.sql("SELECT count(*) FROM review r JOIN booking_request b ON b.id = r.booking_id WHERE r.id = :r AND b.partner_id = :p")
                .param("r", reviewId).param("p", partnerId).query(Long.class).single() > 0;
    }

    public void insert(UUID id, UUID reviewId, UUID partnerId, String subject, String reason, String priority, String comment) {
        jdbc.sql("""
                    INSERT INTO review_complaint(id, review_id, partner_id, reporter_subject, reason, priority, comment)
                    VALUES (:id, :r, :p, :s, :reason, :prio, nullif(btrim(CAST(:c AS text)), ''))""")
                    .param("id", id).param("r", reviewId).param("p", partnerId).param("s", subject).param("reason", reason)
                    .param("prio", priority).param("c", comment).update();
    }

    public Complaint find(UUID id) {
        return jdbc.sql(COMPLAINT_SELECT + " WHERE c.id = :id").param("id", id).query(this::complaint).single();
    }

    /** {@code text} is the normalised search string; blank filters are ignored. */
    public ComplaintPage page(String status, String reason, String priority, String text, OffsetDateTime from, OffsetDateTime to,
                              int limit, int offset) {
        String where = " " + """
                 WHERE (CAST(:st AS text) IS NULL OR c.status = :st) AND (CAST(:rs AS text) IS NULL OR c.reason = :rs)
                   AND (CAST(:pr AS text) IS NULL OR c.priority = :pr)
                   AND (CAST(:from AS timestamptz) IS NULL OR c.created_at >= :from)
                   AND (CAST(:to AS timestamptz) IS NULL OR c.created_at < :to)
                   AND (:q = '' OR strpos(lower(concat_ws(' ', r.comment, b.order_number, p.name, c.comment)), lower(:q)) > 0)""";
        var items = jdbc.sql(COMPLAINT_SELECT + where + " ORDER BY c.created_at DESC, c.id DESC LIMIT :limit OFFSET :offset")
                .param("st", blankToNull(status)).param("rs", blankToNull(reason)).param("pr", blankToNull(priority)).param("from", from)
                .param("to", to).param("q", text).param("limit", limit).param("offset", offset).query(this::complaint).list();
        long total = jdbc.sql("SELECT count(*) FROM review_complaint c JOIN review r ON r.id = c.review_id "
                        + "JOIN booking_request b ON b.id = r.booking_id JOIN partner p ON p.id = c.partner_id" + where)
                .param("st", blankToNull(status)).param("rs", blankToNull(reason)).param("pr", blankToNull(priority)).param("from", from)
                .param("to", to).param("q", text).query(Long.class).single();
        ComplaintCounts counts = jdbc.sql("""
                SELECT count(*) FILTER (WHERE status = 'new'), count(*) FILTER (WHERE status = 'in_work'),
                       count(*) FILTER (WHERE status = 'resolved'), count(*) FILTER (WHERE status = 'rejected')
                FROM review_complaint""")
                .query((rs, n) -> new ComplaintCounts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4))).single();
        return new ComplaintPage(total, counts, items);
    }

    public Optional<Current> lock(UUID id) {
        return jdbc.sql("SELECT status, review_id, seq FROM review_complaint WHERE id = :id FOR UPDATE").param("id", id)
                .query((rs, n) -> new Current(rs.getString(1), rs.getObject(2, UUID.class), rs.getLong(3))).optional();
    }

    public void decide(UUID id, String decision, String note, boolean decided, String actor) {
            jdbc.sql("""
                    UPDATE review_complaint SET status = :st, resolution = coalesce(:res, resolution),
                        decided_by = CASE WHEN :d THEN :actor ELSE decided_by END,
                        decided_at = CASE WHEN :d THEN current_timestamp ELSE decided_at END WHERE id = :id""")
                    .param("id", id).param("st", decision).param("res", note).param("d", decided)
                    .param("actor", actor).update();
    }

    public void hide(String actor, UUID review, String reason) {
        if (jdbc.sql("UPDATE review SET published = false WHERE id = :id AND published").param("id", review).update() > 0) {
            jdbc.sql("INSERT INTO review_moderation_event (review_id, actor_subject, published, reason) VALUES (:id, :a, false, :r)")
                    .param("id", review).param("a", actor).param("r", reason).update();
        }
    }

    public List<Reply> replies(UUID reviewId) {
        return jdbc.sql("SELECT id, author_role, body, created_at FROM review_reply WHERE review_id = :r ORDER BY created_at, id LIMIT 200")
                .param("r", reviewId).query((rs, n) -> new Reply(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getObject(4, OffsetDateTime.class))).list();
    }

    public void insertReply(UUID id, UUID reviewId, String actor, String body) {
        jdbc.sql("INSERT INTO review_reply(id, review_id, author_role, author_subject, body) VALUES (:id, :r, 'control', :a, :b)")
                .param("id", id).param("r", reviewId).param("a", actor).param("b", body).update();
    }

    public Reply reply(UUID id) {
        return jdbc.sql("SELECT id, author_role, body, created_at FROM review_reply WHERE id = :id").param("id", id)
                .query((rs, n) -> new Reply(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getObject(4, OffsetDateTime.class))).single();
    }

    public boolean reviewExists(UUID id) {
        return jdbc.sql("SELECT count(*) FROM review WHERE id = :id").param("id", id).query(Long.class).single() != 0;
    }
}
