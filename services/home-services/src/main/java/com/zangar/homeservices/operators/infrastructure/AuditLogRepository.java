package com.zangar.homeservices.operators.infrastructure;

import com.zangar.homeservices.operators.application.AdminDtos.AuditEntryView;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** The append-only control_audit_log table. */
@Repository
public class AuditLogRepository {
    /** Null fields do not filter. */
    public record Filter(String actor, String action, String targetType, String targetId, OffsetDateTime from, OffsetDateTime to) {}

    private final JdbcClient db;
    private final ObjectMapper mapper;

    AuditLogRepository(JdbcClient db, ObjectMapper mapper) {
        this.db = db;
        this.mapper = mapper;
    }

    public void insert(String actor, String role, String action, String targetType, String targetId,
                       String before, String after, String reason) {
        db.sql("""
                INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id, before_state, after_state, reason)
                VALUES (:actor, :role, :action, :type, :target, CAST(:before AS jsonb), CAST(:after AS jsonb), :reason)
                """).param("actor", actor).param("role", role).param("action", action)
                .param("type", targetType).param("target", targetId)
                .param("before", before)
                .param("after", after)
                .param("reason", reason).update();
    }

    private static final String WHERE = """
                WHERE (CAST(:actor AS text) IS NULL OR actor_subject = :actor) AND (CAST(:action AS text) IS NULL OR action = :action)
                  AND (CAST(:type AS text) IS NULL OR target_type = :type) AND (CAST(:target AS text) IS NULL OR target_id = :target)
                  AND (CAST(:from AS timestamptz) IS NULL OR created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR created_at < :to)""";

    public long count(Filter f) {
        return db.sql("SELECT count(*) FROM control_audit_log " + WHERE).param("actor", f.actor()).param("action", f.action())
                .param("type", f.targetType()).param("target", f.targetId()).param("from", f.from()).param("to", f.to()).query(Long.class).single();
    }

    public List<AuditEntryView> page(Filter f, int limit, int offset) {
        return db.sql("SELECT id, actor_subject, actor_role, action, target_type, target_id, CAST(before_state AS text) AS b, CAST(after_state AS text) AS a, reason, created_at FROM control_audit_log "
                        + WHERE + " ORDER BY created_at DESC, id DESC LIMIT :n OFFSET :o")
                .param("actor", f.actor()).param("action", f.action()).param("type", f.targetType()).param("target", f.targetId())
                .param("from", f.from()).param("to", f.to()).param("n", limit).param("o", offset)
                .query((rs, i) -> new AuditEntryView(rs.getLong("id"), rs.getString("actor_subject"), rs.getString("actor_role"),
                        rs.getString("action"), rs.getString("target_type"), rs.getString("target_id"), json(rs.getString("b")),
                        json(rs.getString("a")), rs.getString("reason"), OperatorRepository.iso(rs, "created_at"))).list();
    }

    private JsonNode json(String text) { return text == null ? null : mapper.readTree(text); }
}
