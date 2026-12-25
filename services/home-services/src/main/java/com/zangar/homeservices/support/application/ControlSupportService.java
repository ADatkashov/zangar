package com.zangar.homeservices.support.application;

import com.zangar.homeservices.support.application.ControlSupportDtos.*;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import com.zangar.homeservices.web.ControlQuery;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Support queue with SLA targets per priority and single-operator assignment. Replies stay in the existing support endpoints. */
@Service
public class ControlSupportService {
    private static final String FROM = " FROM support_request s JOIN support_sla_policy pol ON pol.priority = s.priority "
            + "LEFT JOIN booking_request b ON b.id = s.booking_id";
    private static final String DUE = "(s.created_at + make_interval(mins => pol.first_response_minutes))";
    private static final String ITEM = "SELECT s.id, s.category, s.priority, s.status, left(s.message, 200), b.order_number, s.assignee_subject, "
            + "s.assignee_name, s.created_at, " + DUE + ", s.replied_at, (s.status = 'open' AND " + DUE + " < current_timestamp), "
            + "CASE WHEN s.status = 'open' THEN floor(extract(epoch FROM (" + DUE + " - current_timestamp)) / 60)::bigint END";

    private final JdbcClient jdbc;

    public ControlSupportService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private static QueueItem item(java.sql.ResultSet rs, int n) throws java.sql.SQLException {
        return new QueueItem(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getString(5),
                rs.getString(6), rs.getString(7), rs.getString(8), rs.getObject(9, OffsetDateTime.class), rs.getObject(10, OffsetDateTime.class),
                rs.getObject(11, OffsetDateTime.class), rs.getBoolean(12), rs.getObject(13, Long.class));
    }

    @Transactional(readOnly = true)
    public QueuePage queue(Jwt actor, String status, String priority, String category, String assignee, Boolean overdue, String q, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        require(status, Set.of("open", "answered"));
        require(priority, Set.of("high", "medium", "low"));
        require(assignee, Set.of("me", "unassigned"));
        require(category, Set.of("order", "payment", "app", "other"));
        String where = " WHERE (CAST(:st AS text) IS NULL OR s.status = :st) AND (CAST(:pr AS text) IS NULL OR s.priority = :pr)"
                + " AND (CAST(:ct AS text) IS NULL OR s.category = :ct)"
                + " AND (CAST(:as AS text) IS NULL OR (:as = 'me' AND s.assignee_subject = :me) OR (:as = 'unassigned' AND s.assignee_subject IS NULL))"
                + " AND (CAST(:od AS boolean) IS NULL OR (s.status = 'open' AND " + DUE + " < current_timestamp) = :od)"
                + " AND (:q = '' OR strpos(lower(concat_ws(' ', s.message, b.order_number, s.assignee_name)), lower(:q)) > 0)";
        String text = ControlQuery.text(q);
        var items = jdbc.sql(ITEM + FROM + where + " ORDER BY (s.status = 'open') DESC, " + DUE + " ASC, s.id LIMIT :limit OFFSET :offset")
                .param("st", blank(status)).param("pr", blank(priority)).param("ct", blank(category)).param("as", blank(assignee)).param("me", actor.getSubject())
                .param("od", overdue).param("q", text).param("limit", limit).param("offset", offset).query(ControlSupportService::item).list();
        long total = jdbc.sql("SELECT count(*)" + FROM + where).param("st", blank(status)).param("pr", blank(priority))
                .param("ct", blank(category)).param("as", blank(assignee)).param("me", actor.getSubject()).param("od", overdue).param("q", text).query(Long.class).single();
        QueueCounts counts = jdbc.sql("SELECT count(*) FILTER (WHERE s.status = 'open'), count(*) FILTER (WHERE s.status = 'answered'), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND " + DUE + " < current_timestamp), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND s.assignee_subject IS NULL), "
                        + "count(*) FILTER (WHERE s.status = 'open' AND s.assignee_subject = :me)" + FROM)
                .param("me", actor.getSubject())
                .query((rs, n) -> new QueueCounts(rs.getLong(1), rs.getLong(2), rs.getLong(3), rs.getLong(4), rs.getLong(5))).single();
        return new QueuePage(total, counts, items);
    }

    @Transactional(readOnly = true)
    public Sla sla(int days) {
        if (days < 1 || days > 90) {
            throw ControlQuery.invalid("days must be 1 to 90");
        }
        var since = OffsetDateTime.now().minusDays(days);
        List<PriorityStat> stats = jdbc.sql("SELECT pol.priority, pol.first_response_minutes, "
                        + "count(s.id) FILTER (WHERE s.status = 'open'), "
                        + "count(s.id) FILTER (WHERE s.status = 'open' AND " + DUE + " < current_timestamp) "
                        + "FROM support_sla_policy pol LEFT JOIN support_request s ON s.priority = pol.priority AND s.created_at >= :since "
                        + "GROUP BY pol.priority, pol.first_response_minutes "
                        + "ORDER BY CASE pol.priority WHEN 'high' THEN 0 WHEN 'medium' THEN 1 ELSE 2 END").param("since", since)
                .query((rs, n) -> new PriorityStat(rs.getString(1), rs.getInt(2), rs.getLong(3), rs.getLong(4))).list();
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

    @Transactional
    public QueueItem assign(Jwt actor, UUID id, String assigneeSubject) {
        lock(id);
        String target = assigneeSubject == null || assigneeSubject.isBlank() ? null : assigneeSubject.strip();
        String name = null;
        if (target != null) {
            name = jdbc.sql("SELECT display_name FROM control_operator WHERE subject = :s AND active").param("s", target).query(String.class).optional()
                    .orElse(target.equals(actor.getSubject()) ? displayName(actor) : null);
            if (name == null) {
                throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_assignee", "Assign yourself or an active Control operator");
            }
        }
        jdbc.sql("UPDATE support_request SET assignee_subject = CAST(:s AS text), assignee_name = CAST(:n AS text), "
                        + "assigned_at = CASE WHEN CAST(:s AS text) IS NULL THEN NULL ELSE current_timestamp END WHERE id = :id")
                .param("s", target).param("n", name).param("id", id).update();
        ControlAudit.record(jdbc, actor, target == null ? "support.unassign" : "support.assign", id);
        return one(id);
    }

    @Transactional
    public QueueItem setPriority(Jwt actor, UUID id, String priority) {
        lock(id);
        jdbc.sql("UPDATE support_request SET priority = :p WHERE id = :id").param("p", priority).param("id", id).update();
        ControlAudit.record(jdbc, actor, "support.priority", id);
        return one(id);
    }

    /** Internal notes (slot 073): operators only, oldest first. Customers and partners never see them. */
    @Transactional(readOnly = true)
    public NotePage notes(UUID id, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        exists(id);
        long total = jdbc.sql("SELECT count(*) FROM control_support_note WHERE support_request_id = :id").param("id", id).query(Long.class).single();
        List<Note> items = jdbc.sql("SELECT id, author_name, body, created_at FROM control_support_note WHERE support_request_id = :id "
                        + "ORDER BY created_at, id LIMIT :limit OFFSET :offset").param("id", id).param("limit", limit).param("offset", offset)
                .query((rs, n) -> new Note(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, OffsetDateTime.class))).list();
        return new NotePage(total, items);
    }

    @Transactional
    public Note addNote(Jwt actor, UUID id, String body) {
        lock(id);
        UUID noteId = UUID.randomUUID();
        jdbc.sql("INSERT INTO control_support_note (id, support_request_id, author_subject, author_name, body) VALUES (:n, :id, :s, :a, :b)")
                .param("n", noteId).param("id", id).param("s", actor.getSubject()).param("a", displayName(actor)).param("b", body.strip()).update();
        ControlAudit.record(jdbc, actor, "support.note", id);
        return jdbc.sql("SELECT id, author_name, body, created_at FROM control_support_note WHERE id = :n").param("n", noteId)
                .query((rs, n) -> new Note(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getObject(4, OffsetDateTime.class))).single();
    }

    private void exists(UUID id) {
        jdbc.sql("SELECT id FROM support_request WHERE id = :id").param("id", id).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "support_not_found", "Support request not found"));
    }

    private void lock(UUID id) {
        jdbc.sql("SELECT id FROM support_request WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "support_not_found", "Support request not found"));
    }

    private QueueItem one(UUID id) {
        return jdbc.sql(ITEM + FROM + " WHERE s.id = :id").param("id", id).query(ControlSupportService::item).single();
    }

    private static String displayName(Jwt jwt) {
        String n = jwt.getClaimAsString("name");
        if (n == null || n.isBlank()) {
            n = jwt.getClaimAsString("preferred_username");
        }
        return n == null || n.isBlank() ? "Operator" : n.length() > 80 ? n.substring(0, 80) : n;
    }

    private static String blank(String v) {
        return v == null || v.isEmpty() ? null : v;
    }

    private static void require(String value, Set<String> allowed) {
        if (value != null && !value.isEmpty() && !allowed.contains(value)) {
            throw ControlQuery.invalid("Unknown filter value");
        }
    }
}
