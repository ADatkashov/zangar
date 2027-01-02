package com.zangar.homeservices.trust.api.control;

import com.zangar.homeservices.trust.application.IncidentService;
import com.zangar.homeservices.trust.application.TrustDtos.*;
import com.zangar.homeservices.web.ControlPage;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Security incidents and their timeline. */
@RestController
@RequestMapping("/api/v1/control/security/incidents")
class SecurityIncidentController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_READ')";
    private static final String MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_MANAGE')";

    private final IncidentService incidents;

    SecurityIncidentController(IncidentService incidents) {
        this.incidents = incidents;
    }

    @GetMapping
    @PreAuthorize(READ)
    ControlPage<IncidentView> list(@RequestParam(required = false) String status, @RequestParam(required = false) String severity,
                                   @RequestParam(required = false) String category, @RequestParam(defaultValue = "50") int limit,
                                   @RequestParam(defaultValue = "0") int offset) {
        return incidents.list(status, severity, category, limit, offset);
    }

    @PostMapping
    @PreAuthorize(MANAGE)
    @ResponseStatus(HttpStatus.CREATED)
    IncidentDetail create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateIncident body) {
        return incidents.create(jwt, body);
    }

    @GetMapping("/{id}")
    @PreAuthorize(READ)
    IncidentDetail detail(@PathVariable UUID id) {
        return incidents.detail(id);
    }

    @PutMapping("/{id}/assignment")
    @PreAuthorize(MANAGE)
    IncidentDetail assign(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AssignIncident body) {
        return incidents.assign(jwt, id, body);
    }

    @PutMapping("/{id}/severity")
    @PreAuthorize(MANAGE)
    IncidentDetail severity(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ChangeSeverity body) {
        return incidents.changeSeverity(jwt, id, body);
    }

    @PostMapping("/{id}/status")
    @PreAuthorize(MANAGE)
    IncidentDetail status(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ChangeStatus body) {
        return incidents.changeStatus(jwt, id, body);
    }
}
