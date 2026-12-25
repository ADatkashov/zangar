package com.zangar.homeservices.catalog.api.control;

import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import com.zangar.homeservices.catalog.application.control.ControlOfferService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Control's categories, offers list, visibility and moderation. */
@RestController
@RequestMapping("/api/v1")
class ControlOfferController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    private final ControlOfferService service;

    ControlOfferController(ControlOfferService service) {
        this.service = service;
    }

    @GetMapping("/control/categories")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<CategoryView> controlCategories() { return service.controlCategories(); }

    @PostMapping("/control/categories")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<CategoryView> createCategory(@Valid @RequestBody CategoryInput body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.createCategory(body));
    }

    @PutMapping("/control/categories/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    CategoryView updateCategory(@PathVariable UUID id, @Valid @RequestBody CategoryInput body) { return service.updateCategory(id, body); }

    @GetMapping("/control/services")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlServiceView> controlServices() { return service.controlServices(); }

    @PostMapping("/control/services/{id}/activate")
    @PreAuthorize(CATALOG_WRITE)
    List<ControlServiceView> controlActivate(@PathVariable UUID id) { return service.setServiceActive(id, true); }

    @PostMapping("/control/services/{id}/deactivate")
    @PreAuthorize(CATALOG_WRITE)
    List<ControlServiceView> controlDeactivate(@PathVariable UUID id) { return service.setServiceActive(id, false); }

    @PostMapping("/control/services/{id}/moderation")
    @PreAuthorize(CATALOG_WRITE)
    @Transactional
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void moderate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ModerationDecision body) {
        service.moderate(jwt, id, body);
    }
}
