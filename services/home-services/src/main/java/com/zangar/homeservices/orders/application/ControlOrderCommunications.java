package com.zangar.homeservices.orders.application;

import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.domain.BookingTime;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * What Control can see about communication on one order (slot 044), only from data that is really stored: the order
 * history, dispute and support threads, call requests (never recordings or numbers), operator actions and internal notes.
 * There are no in-order chat messages between client and specialist, so none are shown.
 */
@Service
public class ControlOrderCommunications {
    public record Item(String kind, String at, String actorRole, String action, String text) {}

    public record Feed(UUID orderId, List<Item> items, boolean truncated) {}

    static final int LIMIT = 200;

    private final JdbcClient jdbc;

    public ControlOrderCommunications(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Feed feed(UUID id) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE id = :id)").param("id", id).query(Boolean.class).single()) throw BookingAccess.notFound();
        List<Item> rows = jdbc.sql("""
                SELECT kind, at, role, action, body FROM (
                  SELECT 'order_event' AS kind, e.created_at AS at, e.actor_role AS role, e.action AS action,
                         CASE WHEN e.actor_role = 'control' THEN e.detail END AS body
                    FROM booking_event e WHERE e.booking_id = :id
                  UNION ALL
                  SELECT 'dispute', m.created_at, m.author_role, 'dispute_message', m.body
                    FROM dispute_message m JOIN dispute d ON d.id = m.dispute_id WHERE d.booking_id = :id
                  UNION ALL
                  SELECT 'support', s.created_at, 'consumer', 'support_request', s.message
                    FROM support_request s WHERE s.booking_id = :id
                  UNION ALL
                  SELECT 'support', sm.created_at, sm.author_role, 'support_message', sm.body
                    FROM support_message sm JOIN support_request s ON s.id = sm.support_id WHERE s.booking_id = :id
                  UNION ALL
                  SELECT 'call', c.created_at, 'system', 'call_requested', NULL FROM booking_call_session c WHERE c.booking_id = :id
                  UNION ALL
                  SELECT 'operator_action', a.created_at, 'control', a.action, a.reason FROM control_order_action a WHERE a.booking_id = :id
                  UNION ALL
                  SELECT 'internal_note', n.created_at, 'control', 'note', n.body FROM booking_control_note n WHERE n.booking_id = :id
                ) f ORDER BY at DESC, kind LIMIT :lim""")
                .param("id", id).param("lim", LIMIT + 1)
                .query((rs, i) -> new Item(rs.getString(1), BookingTime.iso(rs.getObject(2, OffsetDateTime.class)), rs.getString(3), rs.getString(4), rs.getString(5))).list();
        boolean truncated = rows.size() > LIMIT;
        return new Feed(id, truncated ? rows.subList(0, LIMIT) : rows, truncated);
    }

    @Transactional
    public Item addNote(String actor, UUID id, String body) {
        String text = body == null ? "" : body.strip();
        if (text.isEmpty() || text.length() > 1000) throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_note", "A note must be 1 to 1000 characters");
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE id = :id)").param("id", id).query(Boolean.class).single()) throw BookingAccess.notFound();
        OffsetDateTime at = jdbc.sql("INSERT INTO booking_control_note (id, booking_id, author_subject, body) VALUES (:n, :b, :a, :t) RETURNING created_at")
                .param("n", UUID.randomUUID()).param("b", id).param("a", actor).param("t", text).query(OffsetDateTime.class).single();
        return new Item("internal_note", BookingTime.iso(at), "control", "note", text);
    }
}
