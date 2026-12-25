package com.zangar.homeservices.support.infrastructure;

import com.zangar.homeservices.support.application.SupportModels.ControlSupportView;
import com.zangar.homeservices.support.application.control.ControlSupportDtos.Note;
import com.zangar.homeservices.support.application.control.ControlSupportDtos.PriorityStat;
import com.zangar.homeservices.support.application.control.ControlSupportDtos.QueueCounts;
import com.zangar.homeservices.support.application.control.ControlSupportDtos.QueueItem;
import com.zangar.homeservices.support.application.control.ControlSupportDtos.Sla;
import com.zangar.homeservices.web.ControlAudit;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** The Control queue: SLA figures, assignment, internal notes and replies. */
@Repository
public class ControlSupportRepository {
    private static final String FROM = " FROM support_request s JOIN support_sla_policy pol ON pol.priority = s.priority "
            + "LEFT JOIN booking_request b ON b.id = s.booking_id";
    private static final String DUE = "(s.created_at + make_interval(mins => pol.first_response_minutes))";
    private static final String ITEM = "SELECT s.id, s.category, s.priority, s.status, left(s.message, 200), b.order_number, s.assignee_subject, "
            + "s.assignee_name, s.created_at, " + DUE + ", s.replied_at, (s.status = 'open' AND " + DUE + " < current_timestamp), "
            + "CASE WHEN s.status = 'open' THEN floor(extract(epoch FROM (" + DUE + " - current_timestamp)) / 60)::bigint END";

    private static final String WHERE = " WHERE (CAST(:st AS text) IS NULL OR s.status = :st) AND (CAST(:pr AS text) IS NULL OR s.priority = :pr)"
            + " AND (CAST(:ct AS text) IS NULL OR s.category = :ct)"
            + " AND (CAST(:as AS text) IS NULL OR (:as = 'me' AND s.assignee_subject = :me) OR (:as = 'unassigned' AND s.assignee_subject IS NULL))"
            + " AND (CAST(:od AS boolean) IS NULL OR (s.status = 'open' AND " + DUE + " < current_timestamp) = :od)"
            + " AND (:q = '' OR strpos(lower(concat_ws(' ', s.message, b.order_number, s.assignee_name)), lower(:q)) > 0)";
    private final JdbcClient jdbc;

    ControlSupportRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static QueueItem item(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new QueueItem(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), rs.getString(7), rs.getString(8), rs.getObject(9, OffsetDateTime.class), rs.getObject(10, OffsetDateTime.class),
                rs.getObject(11, OffsetDateTime.class), rs.getBoolean(12), rs.getObject(13, Long.class));
    }

    /** The queue filters; null or empty strings do not filter. */
    public record QueueFilter(String status, String priority, String category, String assignee, String me, Boolean overdue, String text) {}

    public List<QueueItem> queue(QueueFilter f, int limit, int offset) {
        return jdbc.sql(ITEM + FROM + WHERE + " ORDER BY (s.status = 'open') DESC, " + DUE + " ASC, s.id LIMIT :limit OFFSET :offset")
                .param("st", blank(f.status())).param("pr", blank(f.priority())).param("ct", blank(f.category())).param("as", blank(f.assignee())).param("me", f.me())
                .param("od", f.overdue()).param("q", f.text()).param("limit", limit).param("offset", offset).query(ControlSupportRepository::item).list();
    }

    public long total(QueueFilter f) {
        return jdbc.sql("SELECT count(*)" + FROM + WHERE).param("st", blank(f.status())).param("pr", blank(f.priority()))
                .param("ct", blank(f.category())).param("as", blank(f.assignee())).param("me", f.me()).param("od", f.overdue()).param("q", f.text()).query(Long.class).single();
    }

    public QueueCounts counts(String me) {
        return jdbc.sql("SELECT count(*) FILTER (WHERE s.status = 'open'), count(*) FILTER (WHERE s.status = 'answered'), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND " + DUE + " < current_timestamp), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND s.assignee_subject IS NULL), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND s.assignee_subject = :me)" + FROM)
                .param("me", me)
                .query((rs, n) -> new QueueCounts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5))).single();
    }

    public List<PriorityStat> priorityStats(OffsetDateTime since) {
        return jdbc.sql("SELECT pol.priority, pol.first_response_minutes, "
                        + "count(s.id) FILTER (WHERE s.status = 'open'), "
                        + "count(s.id) FILTER (WHERE s.status = 'open' AND " + DUE + " < current_timestamp) "
                        + "FROM support_sla_policy pol LEFT JOIN support_request s ON s.priority = pol.priority AND s.created_at >= :since "
                        + "GROUP BY pol.priority, pol.first_response_minutes "
                        + "ORDER BY CASE pol.priority WHEN 'high' THEN 0 WHEN 'medium' THEN 1 ELSE 2 END").param("since", since)
                .query((rs, n) -> new PriorityStat(rs.getString(1), rs.getInt(2), rs.getLong(3), rs.getLong(4))).list();
    }

    public Sla sla(int days, OffsetDateTime since, List<PriorityStat> stats) {
        return jdbc.sql("SELECT count(*), count(*) FILTER (WHERE s.status = 'open'), count(*) FILTER (WHERE s.status = 'answered'), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND " + DUE + " < current_timestamp), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND s.assignee_subject IS NULL), "
                        + "round(avg(extract(epoch FROM (s.replied_at - s.created_at)) / 60) FILTER (WHERE s.status = 'answered'))::bigint, "
                        + "count(*) FILTER (WHERE s.status = 'answered' AND s.replied_at <= " + DUE + ") "
                        + "FROM support_request s JOIN support_sla_policy pol ON pol.priority = s.priority WHERE s.created_at >= :since")
                .param("since", since).query((rs, n) -> {
                    long answered = rs.getLong(3);
                    Integer within = answered == 0 ? null : (int) Math.round(100.0 * rs.getLong(7) / answered);
                    return new Sla(days, rs.getLong(1), rs.getLong(2), answered, rs.getLong(4), rs.getLong(5), rs.getObject(6, Long.class), within, stats);
                }).single();
    }

    public Optional<String> activeOperatorName(String subject) {
        return jdbc.sql("SELECT display_name FROM control_operator WHERE subject = :s AND active").param("s", subject).query(String.class).optional();
    }

    public void assign(UUID id, String subject, String name) {
        jdbc.sql("UPDATE support_request SET assignee_subject = CAST(:s AS text), assignee_name = CAST(:n AS text), "
                        + "assigned_at = CASE WHEN CAST(:s AS text) IS NULL THEN NULL ELSE current_timestamp END WHERE id = :id")
                .param("s", subject).param("n", name).param("id", id).update();
    }

    public void setPriority(UUID id, String priority) {
        jdbc.sql("UPDATE support_request SET priority = :p WHERE id = :id").param("p", priority).param("id", id).update();
    }

    public long countNotes(UUID id) {
        return jdbc.sql("SELECT count(*) FROM control_support_note WHERE support_request_id = :id").param("id", id).query(Long.class).single();
    }

    public List<Note> notes(UUID id, int limit, int offset) {
        return jdbc.sql("SELECT id, author_name, body, created_at FROM control_support_note WHERE support_request_id = :id "
                        + "ORDER BY created_at, id LIMIT :limit OFFSET :offset").param("id", id).param("limit", limit).param("offset", offset)
                .query((rs, n) -> new Note(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, OffsetDateTime.class))).list();
    }

    public void insertNote(UUID noteId, UUID id, String author, String authorName, String body) {
        jdbc.sql("INSERT INTO control_support_note (id, support_request_id, author_subject, author_name, body) VALUES (:n, :id, :s, :a, :b)")
                .param("n", noteId).param("id", id).param("s", author).param("a", authorName).param("b", body).update();
    }

    public Note note(UUID noteId) {
        return jdbc.sql("SELECT id, author_name, body, created_at FROM control_support_note WHERE id = :n").param("n", noteId)
                .query((rs, n) -> new Note(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, OffsetDateTime.class))).single();
    }

    public Optional<UUID> find(UUID id) {
        return jdbc.sql("SELECT id FROM support_request WHERE id = :id").param("id", id).query(UUID.class).optional();
    }

    /** Locks the request row. */
    public Optional<UUID> lock(UUID id) {
        return jdbc.sql("SELECT id FROM support_request WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional();
    }

    public QueueItem one(UUID id) {
        return jdbc.sql(ITEM + FROM + " WHERE s.id = :id").param("id", id).query(ControlSupportRepository::item).single();
    }

    /** Every status (or one when filtered), newest first, with linked-order context. */
    public List<ControlSupportView> requests(String status) {
        return jdbc.sql("""
                SELECT s.id, s.category, s.booking_id, s.message, s.status, s.reply, s.created_at, s.replied_at,
                       b.order_number, o.title, p.name, sp.name, b.slot_start
                FROM support_request s
                LEFT JOIN booking_request b ON b.id = s.booking_id
                LEFT JOIN service_offer o ON o.id = b.offer_id
                LEFT JOIN partner p ON p.id = b.partner_id
                LEFT JOIN specialist sp ON sp.id = b.specialist_id
                WHERE (CAST(:st AS text) IS NULL OR s.status = :st)
                ORDER BY s.created_at DESC, s.id DESC LIMIT 200""")
                .param("st", status)
                .query((rs, n) -> new ControlSupportView(
                        rs.getObject(1, UUID.class), rs.getString(2), rs.getObject(3, UUID.class), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getObject(7, OffsetDateTime.class), rs.getObject(8, OffsetDateTime.class),
                        rs.getString(9), rs.getString(10), rs.getString(11), rs.getString(12), rs.getObject(13, OffsetDateTime.class)))
                .list();
    }

    public int answerOpen(UUID id, String reply) {
        return jdbc.sql("UPDATE support_request SET status = 'answered', reply = :r, replied_at = current_timestamp WHERE id = :id AND status = 'open'").param("id", id).param("r", reply).update();
    }

    public long countRequests(UUID id) {
        return jdbc.sql("SELECT count(*) FROM support_request WHERE id = :id").param("id", id).query(Long.class).single();
    }

    public void insertReplyMessage(UUID id, String reply) {
        jdbc.sql("INSERT INTO support_message(id, support_id, author_role, author_subject, body) VALUES (:id, :s, 'control', 'control', :b)")
                .param("id", UUID.randomUUID()).param("s", id).param("b", reply).update();
    }

    private static String blank(String v) {
        return v == null || v.isEmpty() ? null : v;
    }

    public void audit(Jwt actor, String action, UUID id) {
        ControlAudit.record(jdbc, actor, action, id);
    }
}
