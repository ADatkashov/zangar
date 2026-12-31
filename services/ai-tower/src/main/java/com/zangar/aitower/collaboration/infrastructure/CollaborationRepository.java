package com.zangar.aitower.collaboration.infrastructure;

import static com.zangar.aitower.shared.Db.array;
import static com.zangar.aitower.shared.Db.instant;
import static com.zangar.aitower.shared.Db.list;
import static com.zangar.aitower.shared.Db.ts;

import com.zangar.aitower.collaboration.domain.Decision;
import com.zangar.aitower.collaboration.domain.Message;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class CollaborationRepository {
    private final JdbcClient jdbc;

    CollaborationRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** False when the sender already used this idempotency key. */
    public boolean add(Message m, String idempotencyKey) {
        return jdbc.sql("""
                INSERT INTO message (id, sender, recipient, type, priority, subject, body, task_id, reply_to, thread_depth,
                                     idempotency_key, status, created_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (sender, idempotency_key) DO NOTHING
                """).params(m.id(), m.sender(), m.recipient(), m.type(), m.priority(), m.subject(), m.body(), m.taskId(),
                m.replyTo(), m.threadDepth(), idempotencyKey, m.status(), ts(m.createdAt())).update() == 1;
    }

    public Optional<Message> byKey(String sender, String key) {
        return jdbc.sql("SELECT * FROM message WHERE sender = ? AND idempotency_key = ?").params(sender, key)
                .query(Message.class).optional();
    }

    public Optional<Message> message(UUID id) {
        return jdbc.sql("SELECT * FROM message WHERE id = ?").param(id).query(Message.class).optional();
    }

    public List<Message> latest() {
        return jdbc.sql("SELECT * FROM message ORDER BY seq DESC LIMIT 200").query(Message.class).list();
    }

    /** Unacknowledged mail, redelivered until acknowledged. */
    public List<Message> deliver(String recipient, Instant now) {
        jdbc.sql("UPDATE message SET status = 'DELIVERED', delivered_at = ? WHERE recipient = ? AND status = 'PENDING'")
                .params(ts(now), recipient).update();
        return jdbc.sql("SELECT * FROM message WHERE recipient = ? AND status = 'DELIVERED' ORDER BY priority, seq LIMIT 20")
                .param(recipient).query(Message.class).list();
    }

    public int acknowledge(UUID id, String recipient, Instant now) {
        return jdbc.sql("""
                UPDATE message SET status = 'ACKNOWLEDGED', acknowledged_at = coalesce(acknowledged_at, ?)
                WHERE id = ? AND recipient = ? AND status <> 'PENDING'
                """).params(ts(now), id, recipient).update();
    }

    public void add(Decision d) {
        jdbc.sql("""
                INSERT INTO decision (id, category, question, question_key, context, options, recommendation, initiator,
                                      responsible, task_id, created_at)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (question_key) DO NOTHING
                """).params(d.id(), d.category().name(), d.question(), Decision.questionKey(d.category(), d.question()),
                d.context(), array(d.options()), d.recommendation(), d.initiator(), d.responsible(), d.taskId(),
                ts(d.createdAt())).update();
    }

    public Optional<Decision> byQuestion(String key) {
        return jdbc.sql("SELECT * FROM decision WHERE question_key = ?").param(key).query((rs, i) -> decision(rs)).optional();
    }

    public Optional<Decision> decision(UUID id) {
        return jdbc.sql("SELECT * FROM decision WHERE id = ?").param(id).query((rs, i) -> decision(rs)).optional();
    }

    public List<Decision> decisions() {
        return jdbc.sql("SELECT * FROM decision ORDER BY (answer IS NOT NULL), created_at DESC LIMIT 200")
                .query((rs, i) -> decision(rs)).list();
    }

    public long openDecisions() {
        return jdbc.sql("SELECT count(*) FROM decision WHERE answer IS NULL").query(Long.class).single();
    }

    /** A decision is written once. */
    public int answer(UUID id, String answer, String rationale, String by, Instant at) {
        return jdbc.sql("UPDATE decision SET answer = ?, rationale = ?, decided_by = ?, decided_at = ? WHERE id = ? AND answer IS NULL")
                .params(answer, rationale, by, ts(at), id).update();
    }

    private static Decision decision(ResultSet rs) throws SQLException {
        return new Decision(rs.getObject("id", UUID.class), Decision.Category.valueOf(rs.getString("category")),
                rs.getString("question"), rs.getString("context"), list(rs, "options"), rs.getString("recommendation"),
                rs.getString("initiator"), rs.getString("responsible"), rs.getObject("task_id", UUID.class),
                rs.getString("answer"), rs.getString("rationale"), rs.getString("decided_by"), instant(rs, "created_at"),
                instant(rs, "decided_at"));
    }
}
