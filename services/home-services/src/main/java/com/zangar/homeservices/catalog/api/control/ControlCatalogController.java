package com.zangar.homeservices.catalog.api.control;

import com.zangar.homeservices.catalog.application.ControlCatalogDtos.AttributeView;
import com.zangar.homeservices.catalog.application.ControlCatalogDtos.AttributesInput;
import com.zangar.homeservices.catalog.application.ControlCatalogDtos.ServiceDetail;
import com.zangar.homeservices.catalog.application.ControlCatalogDtos.ServiceInput;
import com.zangar.homeservices.catalog.application.control.ControlCatalogService;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control catalog editor (slots 054 create, 055 edit, 060 attributes). Moderation toggles stay in the existing controllers. */
@RestController
@RequestMapping("/api/v1/control/services")
class ControlCatalogController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    private final ControlCatalogService service;

    ControlCatalogController(ControlCatalogService service) {
        this.service = service;
    }

    @PostMapping
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<ServiceDetail> create(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ServiceInput body) {
        ServiceDetail created = service.create(actor, body);
        return ResponseEntity.status(HttpStatus.CREATED).location(URI.create("/api/v1/control/services/" + created.id())).body(created);
    }

    @GetMapping("/{id}")
    @PreAuthorize(ORDERS_READ)
    ServiceDetail detail(@PathVariable UUID id) {
        return service.detail(id);
    }

    @PutMapping("/{id}")
    @PreAuthorize(CATALOG_WRITE)
    ServiceDetail update(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ServiceInput body) {
        return service.update(actor, id, body);
    }

    @GetMapping("/{id}/attributes")
    @PreAuthorize(ORDERS_READ)
    List<AttributeView> attributes(@PathVariable UUID id) {
        return service.getAttributes(id);
    }

    @PutMapping("/{id}/attributes")
    @PreAuthorize(CATALOG_WRITE)
    List<AttributeView> replaceAttributes(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                                          @Valid @RequestBody AttributesInput body) {
        return service.replaceAttributes(actor, id, body.items());
    }
}
