package com.zangar.beauty.operators.api.control;

import com.zangar.beauty.operators.application.AuditLogService;
import com.zangar.beauty.operators.domain.AuditEntry;
import com.zangar.beauty.operators.domain.AuditFilter;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import java.time.OffsetDateTime;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Read side of the append-only audit log. */
@RestController
public class AuditLogController {
    private final AuditLogService log;

    public AuditLogController(AuditLogService log) { this.log = log; }

    @GetMapping("/api/v1/control/audit-log")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'AUDIT_READ')")
    PageResult<AuditEntry> page(
            @RequestParam(required = false) String actor,
            @RequestParam(required = false) String action,
            @RequestParam(required = false) String targetType,
            @RequestParam(required = false) String targetId,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) OffsetDateTime to,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return log.page(new AuditFilter(actor, action, targetType, targetId, from, to), new PageQuery(page, size));
    }
}
