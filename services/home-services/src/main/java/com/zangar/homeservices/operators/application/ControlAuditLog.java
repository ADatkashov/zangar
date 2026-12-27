package com.zangar.homeservices.operators.application;

import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.operators.infrastructure.AuditLogRepository;
import java.util.Map;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import tools.jackson.databind.ObjectMapper;

/** Append-only audit writer (ADR-016). Joins the caller's transaction. Pass only small non-personal state maps. */
@Component
public class ControlAuditLog {
    private final AuditLogRepository log;
    private final ObjectMapper mapper;

    ControlAuditLog(AuditLogRepository log, ObjectMapper mapper) {
        this.log = log;
        this.mapper = mapper;
    }

    public void record(Jwt actor, OperatorRole role, String action, String targetType, String targetId,
                       Map<String, ?> before, Map<String, ?> after, String reason) {
        log.insert(actor.getSubject(), role.code(), action, targetType, targetId,
                before == null ? null : mapper.writeValueAsString(before),
                after == null ? null : mapper.writeValueAsString(after),
                reason == null || reason.isBlank() ? null : reason.strip());
    }
}
