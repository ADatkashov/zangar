package com.zangar.homeservices.orderchat.infrastructure;

import com.zangar.homeservices.orderchat.application.ChatViews.Message;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class OrderChatRepository {
    public record Order(String status, UUID specialistId) {}
    public record Marker(long delivered, long read) {}

    private static final String COLUMNS = "SELECT id,client_message_id,seq,author_role,body,created_at FROM order_chat_message";

    private final JdbcClient jdbc;

    OrderChatRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    public Optional<Order> order(UUID bookingId) { return order(bookingId, ""); }

    /** Holds the order row so a message cannot slip in while the order is being closed or reassigned. */
    public Optional<Order> lockedOrder(UUID bookingId) { return order(bookingId, " FOR UPDATE"); }

    private Optional<Order> order(UUID bookingId, String lock) {
        return jdbc.sql("SELECT status,specialist_id FROM booking_request WHERE id=:b" + lock).param("b", bookingId)
                .query((r, i) -> new Order(r.getString(1), r.getObject(2, UUID.class))).optional();
    }

    public boolean hasCase(UUID bookingId) {
        return jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM dispute WHERE booking_id=:b)
                    OR EXISTS (SELECT 1 FROM support_request WHERE booking_id=:b)""")
                .param("b", bookingId).query(Boolean.class).single();
    }

    /**
     * Up to {@code limit + 1} rows so the caller knows whether more exist, returned oldest first.
     *
     * @param specialistId only the messages held with this specialist, or null for the whole order
     * @param after        rows following this sequence number; otherwise the latest rows before {@code before}
     */
    public List<Message> page(UUID bookingId, UUID specialistId, Long before, Long after, int limit) {
        var sql = new StringBuilder(COLUMNS).append(" WHERE booking_id=:b");
        if (specialistId != null) sql.append(" AND specialist_id=:s");
        if (after != null) sql.append(" AND seq>:after ORDER BY seq");
        else sql.append(before == null ? "" : " AND seq<:before").append(" ORDER BY seq DESC");
        sql.append(" LIMIT ").append(limit + 1);
        var query = jdbc.sql(sql.toString()).param("b", bookingId);
        if (specialistId != null) query = query.param("s", specialistId);
        if (after != null) query = query.param("after", after);
        else if (before != null) query = query.param("before", before);
        var rows = new ArrayList<>(query.query(this::message).list());
        if (after == null) Collections.reverse(rows);
        return rows;
    }

    public int unread(UUID bookingId, UUID specialistId, String otherRole, long readSeq) {
        return jdbc.sql("SELECT count(*) FROM order_chat_message WHERE booking_id=:b AND author_role=:r AND seq>:seq"
                        + (specialistId == null ? "" : " AND specialist_id=:s"))
                .params(specialistId == null ? java.util.Map.of("b", bookingId, "r", otherRole, "seq", readSeq)
                        : java.util.Map.of("b", bookingId, "r", otherRole, "seq", readSeq, "s", specialistId))
                .query(Integer.class).single();
    }

    public Optional<Message> ownMessage(UUID bookingId, String author, UUID clientMessageId) {
        return jdbc.sql(COLUMNS + " WHERE booking_id=:b AND author_subject=:a AND client_message_id=:c")
                .param("b", bookingId).param("a", author).param("c", clientMessageId).query(this::message).optional();
    }

    public int count(UUID bookingId) {
        return jdbc.sql("SELECT count(*) FROM order_chat_message WHERE booking_id=:b").param("b", bookingId)
                .query(Integer.class).single();
    }

    public int countSince(UUID bookingId, String author, OffsetDateTime since) {
        return jdbc.sql("SELECT count(*) FROM order_chat_message WHERE booking_id=:b AND author_subject=:a AND created_at>:since")
                .param("b", bookingId).param("a", author).param("since", since).query(Integer.class).single();
    }

    public void insert(UUID id, UUID clientMessageId, UUID bookingId, UUID specialistId, String role, String author, String body) {
        jdbc.sql("INSERT INTO order_chat_message(id,client_message_id,booking_id,specialist_id,author_role,author_subject,body) "
                        + "VALUES(:id,:c,:b,:s,:r,:a,:body)")
                .param("id", id).param("c", clientMessageId).param("b", bookingId).param("s", specialistId).param("r", role)
                .param("a", author).param("body", body).update();
    }

    /** First message held with this specialist; past the end of the history when there is none yet. */
    public long threadStart(UUID bookingId, UUID specialistId) {
        return jdbc.sql("""
                SELECT coalesce(min(seq) FILTER (WHERE specialist_id=:s), max(seq)+1, 0)
                  FROM order_chat_message WHERE booking_id=:b""")
                .param("b", bookingId).param("s", specialistId).query(Long.class).single();
    }

    /** Markers only move forward and never past what exists, so repeating them emits no further signal. */
    public void receipt(UUID bookingId, UUID thread, String subject, String role, long delivered, long read) {
        jdbc.sql("""
                INSERT INTO order_chat_receipt AS r (booking_id,subject,reader_role,delivered_seq,read_seq)
                SELECT :b,:s,:role,least(:delivered,max(seq)),least(:read,max(seq))
                  FROM order_chat_message WHERE booking_id=:b AND (CAST(:t AS uuid) IS NULL OR specialist_id=:t)
                HAVING count(*)>0
                ON CONFLICT (booking_id,subject) DO UPDATE
                   SET delivered_seq=greatest(r.delivered_seq,excluded.delivered_seq),
                       read_seq=greatest(r.read_seq,excluded.read_seq), updated_at=clock_timestamp()
                 WHERE r.delivered_seq<excluded.delivered_seq OR r.read_seq<excluded.read_seq""")
                .param("b", bookingId).param("s", subject).param("role", role).param("delivered", delivered)
                .param("read", read).param("t", thread, java.sql.Types.OTHER).update();
    }

    public Marker marker(UUID bookingId, String subject) {
        return markers("subject=:v", bookingId, subject);
    }

    public Marker markerOfRole(UUID bookingId, String role) {
        return markers("reader_role=:v", bookingId, role);
    }

    private Marker markers(String condition, UUID bookingId, String value) {
        return jdbc.sql("SELECT coalesce(max(delivered_seq),0),coalesce(max(read_seq),0) FROM order_chat_receipt "
                        + "WHERE booking_id=:b AND " + condition)
                .param("b", bookingId).param("v", value).query((r, i) -> new Marker(r.getLong(1), r.getLong(2))).single();
    }

    private Message message(java.sql.ResultSet r, int row) throws java.sql.SQLException {
        return new Message(r.getObject(1, UUID.class), r.getObject(2, UUID.class), r.getLong(3), r.getString(4),
                r.getString(5), r.getObject(6, OffsetDateTime.class));
    }
}
