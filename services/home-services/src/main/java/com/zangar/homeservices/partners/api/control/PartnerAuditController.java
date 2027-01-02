package com.zangar.homeservices.partners.api.control;

import com.zangar.homeservices.partners.application.ControlPartnerService;
import com.zangar.homeservices.partners.application.PartnerDtos.Entry;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/** Read-only Control view of a business's membership changes (ADR 015). */
@RestController
@RequestMapping("/api/v1")
class PartnerAuditController {
    private static final String AUDIT_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'AUDIT_READ')";

    private final ControlPartnerService service;

    PartnerAuditController(ControlPartnerService service) {
        this.service = service;
    }

    @GetMapping("/control/partners/{id}/member-audit")
    @PreAuthorize(AUDIT_READ)
    List<Entry> audit(@PathVariable UUID id, @RequestParam(defaultValue = "100") int limit) {
        return service.memberAudit(id, limit);
    }
}
