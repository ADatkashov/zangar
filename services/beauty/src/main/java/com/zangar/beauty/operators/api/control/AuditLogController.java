package com.zangar.beauty.operators.api.control;

import com.zangar.beauty.shared.Merged;
import java.util.Comparator;
import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.shared.Routed;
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
@Routed(Routed.By.IN_HANDLER)
public class AuditLogController {
    private final Shards shards;
    private final AuditLogService log;

    public AuditLogController(AuditLogService log, Shards shards) { this.shards = shards; this.log = log; }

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
        var filter = new AuditFilter(actor, action, targetType, targetId, from, to);
        // Each shard records the actions it executed; identifiers are only unique within a shard.
        return Merged.page(shards, new PageQuery(page, size), Merged.by(
                Comparator.comparing(AuditEntry::createdAt, Comparator.reverseOrder())
                        .thenComparing(AuditEntry::id, Comparator.reverseOrder())), p -> log.page(filter, p));
    }
}
