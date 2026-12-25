package com.zangar.homeservices.orders.infrastructure;

import com.zangar.homeservices.orders.application.ControlOrderDtos.Item;
import com.zangar.homeservices.shared.WireTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Everything stored about communication on one order, and the internal notes. */
@Repository
public class ControlOrderCommunicationsRepository {
    private final JdbcClient jdbc;

    ControlOrderCommunicationsRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean orderExists(UUID id) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE id = :id)").param("id", id).query(Boolean.class).single();
    }

    public List<Item> feed(UUID id, int limit) {
        return jdbc.sql("""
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
                .param("id", id).param("lim", limit)
                .query((rs, i) -> new Item(rs.getString(1), WireTime.iso(rs.getObject(2, OffsetDateTime.class)), rs.getString(3), rs.getString(4), rs.getString(5))).list();
    }

    public OffsetDateTime addNote(UUID id, String actor, String text) {
        return jdbc.sql("INSERT INTO booking_control_note (id, booking_id, author_subject, body) VALUES (:n, :b, :a, :t) RETURNING created_at")
                .param("n", UUID.randomUUID()).param("b", id).param("a", actor).param("t", text).query(OffsetDateTime.class).single();
    }
}
