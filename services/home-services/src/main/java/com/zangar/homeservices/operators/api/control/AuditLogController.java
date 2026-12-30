package com.zangar.homeservices.operators.api.control;

import com.zangar.homeservices.operators.application.AdminDtos.AuditPage;
import com.zangar.homeservices.operators.application.AdminDtos.ConfigurationPage;
import com.zangar.homeservices.operators.application.AuditLogService;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Read side of the append-only audit log (slot 107). super_admin only. */
@RestController
@RequestMapping("/api/v1/control")
class AuditLogController {
    private final AuditLogService log;

    AuditLogController(AuditLogService log) {
        this.log = log;
    }

    @GetMapping("/audit-log")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'AUDIT_READ')")
    AuditPage page(@RequestParam(required = false) String actor, @RequestParam(required = false) String action,
                   @RequestParam(required = false) String targetType, @RequestParam(required = false) String targetId,
                   @RequestParam(required = false) String from, @RequestParam(required = false) String to,
                   @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        return log.page(actor, action, targetType, targetId, from, to, limit, offset);
    }

    @GetMapping("/configuration-log")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'AUDIT_READ')")
    ConfigurationPage changes(@RequestParam(required = false) String actor, @RequestParam(required = false) String action,
                              @RequestParam(required = false) String resourceId, @RequestParam(required = false) String from,
                              @RequestParam(required = false) String to, @RequestParam(defaultValue = "50") int limit,
                              @RequestParam(defaultValue = "0") int offset) {
        return log.changes(actor, action, resourceId, from, to, limit, offset);
    }
}
