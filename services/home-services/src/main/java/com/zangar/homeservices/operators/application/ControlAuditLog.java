package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.operators.domain.OperatorRole;
import java.util.Map;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

/** Append-only audit writer (ADR-016). Joins the caller's transaction. Pass only small non-personal state maps. */
@Component
public class ControlAuditLog {
    private final JdbcClient db;
    private final ObjectMapper mapper;

    ControlAuditLog(JdbcClient db, ObjectMapper mapper) {
        this.db = db;
        this.mapper = mapper;
    }

    public void record(Jwt actor, OperatorRole role, String action, String targetType, String targetId,
                       Map<String, ?> before, Map<String, ?> after, String reason) {
        db.sql("""
                INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id, before_state, after_state, reason)
                VALUES (:actor, :role, :action, :type, :target, CAST(:before AS jsonb), CAST(:after AS jsonb), :reason)
                """).param("actor", actor.getSubject()).param("role", role.code()).param("action", action)
                .param("type", targetType).param("target", targetId)
                .param("before", before == null ? null : mapper.writeValueAsString(before))
                .param("after", after == null ? null : mapper.writeValueAsString(after))
                .param("reason", reason == null || reason.isBlank() ? null : reason.strip()).update();
    }
}
