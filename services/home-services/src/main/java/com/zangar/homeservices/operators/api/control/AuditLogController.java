package com.zangar.homeservices.operators.api.control;

import com.zangar.homeservices.operators.application.AdminDtos.AuditEntryView;
import com.zangar.homeservices.operators.application.AdminDtos.AuditPage;
import com.zangar.homeservices.operators.application.AdminService;
import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.time.format.DateTimeParseException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Read side of the append-only audit log (slot 107). super_admin only. */
@RestController
@RequestMapping("/api/v1/control")
class AuditLogController {
    private final JdbcClient db;
    private final ObjectMapper mapper;

    AuditLogController(JdbcClient db, ObjectMapper mapper) {
        this.db = db;
        this.mapper = mapper;
    }

    @GetMapping("/audit-log")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'AUDIT_READ')")
    AuditPage page(@RequestParam(required = false) String actor, @RequestParam(required = false) String action,
                   @RequestParam(required = false) String targetType, @RequestParam(required = false) String targetId,
                   @RequestParam(required = false) String from, @RequestParam(required = false) String to,
                   @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        if (limit < 1 || limit > 100 || offset < 0 || (targetType != null && !targetType.matches("operator|client"))
                || (action != null && !action.matches("[a-z]+\\.[a-z_]+")) || size(actor) || size(targetId)) {
            throw invalid();
        }
        OffsetDateTime fromAt = instant(from), toAt = instant(to);
        String where = """
                WHERE (CAST(:actor AS text) IS NULL OR actor_subject = :actor) AND (CAST(:action AS text) IS NULL OR action = :action)
                  AND (CAST(:type AS text) IS NULL OR target_type = :type) AND (CAST(:target AS text) IS NULL OR target_id = :target)
                  AND (CAST(:from AS timestamptz) IS NULL OR created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR created_at < :to)""";
        long total = db.sql("SELECT count(*) FROM control_audit_log " + where).param("actor", actor).param("action", action)
                .param("type", targetType).param("target", targetId).param("from", fromAt).param("to", toAt).query(Long.class).single();
        var items = db.sql("SELECT id, actor_subject, actor_role, action, target_type, target_id, CAST(before_state AS text) AS b, CAST(after_state AS text) AS a, reason, created_at FROM control_audit_log "
                        + where + " ORDER BY created_at DESC, id DESC LIMIT :n OFFSET :o")
                .param("actor", actor).param("action", action).param("type", targetType).param("target", targetId)
                .param("from", fromAt).param("to", toAt).param("n", limit).param("o", offset)
                .query((rs, i) -> new AuditEntryView(rs.getLong("id"), rs.getString("actor_subject"), rs.getString("actor_role"),
                        rs.getString("action"), rs.getString("target_type"), rs.getString("target_id"), json(rs.getString("b")),
                        json(rs.getString("a")), rs.getString("reason"), AdminService.iso(rs, "created_at"))).list();
        return new AuditPage(total, items);
    }

    private JsonNode json(String text) { return text == null ? null : mapper.readTree(text); }

    private static boolean size(String v) { return v != null && v.length() > 128; }

    private static OffsetDateTime instant(String v) {
        if (v == null || v.isBlank()) return null;
        try {
            return Instant.parse(v).atOffset(ZoneOffset.UTC);
        } catch (DateTimeParseException e) {
            throw invalid();
        }
    }

    private static ApiException invalid() {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_audit_query",
                "limit 1-100, offset >= 0, known filters and ISO-8601 instants (from, to) are required");
    }
}
