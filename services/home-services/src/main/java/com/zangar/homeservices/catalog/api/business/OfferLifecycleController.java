package com.zangar.homeservices.catalog.api.business;

import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import com.zangar.homeservices.catalog.application.OfferLifecycleService;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class OfferLifecycleController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    private final OfferLifecycleService service;
    private final JdbcClient jdbc;

    OfferLifecycleController(OfferLifecycleService service, JdbcClient jdbc) {
        this.service = service;
        this.jdbc = jdbc;
    }

    @PostMapping("/partner/services/{id}/archive")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView archive(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.archive(jwt.getSubject(), id); }

    @PostMapping("/partner/services/{id}/restore")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView restore(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.restore(jwt.getSubject(), id); }

    @PutMapping("/partner/services/{id}/addons")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView addons(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AddonsInput body) {
        return service.replaceAddons(jwt.getSubject(), id, body);
    }

    @GetMapping("/partner/services/{id}/analytics")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceAnalytics analytics(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @RequestParam(defaultValue = "30") int days) {
        if (days != 7 && days != 30 && days != 90) {
            throw new com.zangar.homeservices.web.ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "days must be 7, 30 or 90");
        }
        return service.analytics(jwt.getSubject(), id, days);
    }

    @PostMapping("/control/services/{id}/moderation")
    @PreAuthorize(CATALOG_WRITE)
    @Transactional
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void moderate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ModerationDecision body) {
        service.moderate(id, body);
        ControlAudit.record(jdbc, jwt, "SERVICE_MODERATION_" + body.decision().toUpperCase(), id);
    }
}
