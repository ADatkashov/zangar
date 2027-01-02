package com.zangar.homeservices.restrictions.api.control;

import com.zangar.homeservices.restrictions.application.RestrictionDtos.*;
import com.zangar.homeservices.restrictions.application.RestrictionService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Restrictions of clients and specialists and the appeals against them. Which kinds are visible follows the permission. */
@RestController
@RequestMapping("/api/v1/control/restrictions")
class ControlRestrictionController {
    private static final String MODERATE = "hasAuthority('ROLE_control') and (@operators.can(authentication, 'CLIENTS_BLOCK')"
            + " or @operators.can(authentication, 'CATALOG_WRITE'))";

    private final RestrictionService restrictions;

    ControlRestrictionController(RestrictionService restrictions) {
        this.restrictions = restrictions;
    }

    @GetMapping
    @PreAuthorize(MODERATE)
    RestrictionPage list(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String subjectType,
                         @RequestParam(required = false) String subjectId, @RequestParam(defaultValue = "active") String state,
                         @RequestParam(defaultValue = "false") boolean pendingAppeal,
                         @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return restrictions.list(jwt, subjectType, subjectId, state, pendingAppeal, limit, offset);
    }

    @PostMapping("/{id}/appeal-decision")
    @PreAuthorize(MODERATE)
    Restriction decide(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AppealDecision body) {
        return restrictions.decide(jwt, id, body);
    }
}
