package com.zangar.beauty.operators.application;

import com.zangar.beauty.operators.domain.OperatorRole;
import com.zangar.beauty.operators.infrastructure.AuditLogRepository;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.web.ApiException;
import java.util.Map;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** Records a Control write inside the caller's transaction, so the action and its audit row commit or fail together. */
@Component
public class ControlAuditLog {
    private final AuditLogRepository log;
    private final OperatorDirectory directory;

    private final ObjectProvider<GlobalEvents> global;

    ControlAuditLog(AuditLogRepository log, OperatorDirectory directory, ObjectProvider<GlobalEvents> global) {
        this.global = global;
        this.log = log;
        this.directory = directory;
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void record(Jwt actor, String action, String targetType, Object targetId,
                       Map<String, Object> before, Map<String, Object> after, String reason) {
        String role = directory.roleOf(actor.getSubject()).map(OperatorRole::code)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
        var appended = log.append(actor.getSubject(), role, action, targetType, targetId.toString(), before, after,
                reason == null || reason.isBlank() ? null : reason.strip());
        global.ifAvailable(events -> events.controlAction(appended.id(), appended.at(), actor.getSubject(), action,
                targetType, targetId.toString()));
    }
}
