package com.zangar.beauty.operators.infrastructure;

import com.zangar.beauty.operators.domain.AuditEntry;
import com.zangar.beauty.operators.domain.AuditFilter;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.ObjectMapper;

/** The append-only audit log of Control writes. */
@Repository
public class AuditLogRepository {
    private static final String WHERE = """
            WHERE (CAST(:actor AS text) IS NULL OR actor_subject = :actor)
              AND (CAST(:action AS text) IS NULL OR action = :action)
              AND (CAST(:type AS text) IS NULL OR target_type = :type)
              AND (CAST(:target AS text) IS NULL OR target_id = :target)
              AND (CAST(:from AS timestamptz) IS NULL OR created_at >= :from)
              AND (CAST(:to AS timestamptz) IS NULL OR created_at < :to)
            """;

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    AuditLogRepository(JdbcClient jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public record Appended(long id, java.time.Instant at) { }

    public Appended append(String actor, String actorRole, String action, String targetType, String targetId,
                       Map<String, Object> before, Map<String, Object> after, String reason) {
        return jdbc.sql("""
                        INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id,
                            before_state, after_state, reason)
                        VALUES (:actor, :role, :action, :type, :target, CAST(:before AS jsonb), CAST(:after AS jsonb), :reason)
                        RETURNING id, created_at
                        """)
                .param("actor", actor).param("role", actorRole).param("action", action)
                .param("type", targetType).param("target", targetId)
                .param("before", json(before)).param("after", json(after)).param("reason", reason)
                .query((rs, i) -> new Appended(rs.getLong(1), rs.getObject(2, OffsetDateTime.class).toInstant()))
                .single();
    }

    public long count(AuditFilter filter) {
        return bind(jdbc.sql("SELECT count(*) FROM control_audit_log " + WHERE), filter).query(Long.class).single();
    }

    public List<AuditEntry> page(AuditFilter filter, int limit, long offset) {
        return bind(jdbc.sql("SELECT * FROM control_audit_log " + WHERE + "ORDER BY id DESC LIMIT :n OFFSET :o"), filter)
                .param("n", limit).param("o", offset)
                .query((rs, i) -> entry(rs)).list();
    }

    private static JdbcClient.StatementSpec bind(JdbcClient.StatementSpec statement, AuditFilter filter) {
        return statement.param("actor", filter.actor()).param("action", filter.action())
                .param("type", filter.targetType()).param("target", filter.targetId())
                .param("from", filter.from()).param("to", filter.to());
    }

    private AuditEntry entry(ResultSet rs) throws SQLException {
        return new AuditEntry(rs.getLong("id"), rs.getString("actor_subject"), rs.getString("actor_role"),
                rs.getString("action"), rs.getString("target_type"), rs.getString("target_id"),
                map(rs.getString("before_state")), map(rs.getString("after_state")), rs.getString("reason"),
                rs.getObject("created_at", OffsetDateTime.class));
    }

    private String json(Map<String, Object> value) {
        return value == null ? null : mapper.writeValueAsString(value);
    }

    private Map<String, Object> map(String json) {
        return json == null ? null : mapper.readValue(json, new TypeReference<Map<String, Object>>() {});
    }
}
