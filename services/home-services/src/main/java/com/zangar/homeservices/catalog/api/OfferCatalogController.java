package com.zangar.homeservices.catalog.api;

import com.zangar.homeservices.catalog.application.CatalogDtos.*;
import com.zangar.homeservices.catalog.application.OfferCatalogService;
import com.zangar.homeservices.catalog.application.OfferDtos.*;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class OfferCatalogController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    private final OfferCatalogService service;

    OfferCatalogController(OfferCatalogService service) {
        this.service = service;
    }

    @GetMapping("/services")
    List<ServiceView> services(@RequestParam(defaultValue = "almaty") String city, @RequestParam(required = false) UUID category) {
        return service.services(city.strip().toLowerCase(), category);
    }

    @GetMapping("/categories")
    List<CategoryView> categories() { return service.categories(); }

    @GetMapping("/partner/categories")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<CategoryView> partnerCategories() { return service.categories(); }

    @GetMapping("/services/{id}")
    ServiceView service(@PathVariable UUID id, org.springframework.security.core.Authentication auth) {
        boolean business = auth != null && auth.getAuthorities().stream().anyMatch(a -> "ROLE_business".equals(a.getAuthority()));
        return service.viewService(id, !business);
    }

    @GetMapping("/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ServiceView> partnerServices(@AuthenticationPrincipal Jwt jwt) { return service.partnerOffers(jwt.getSubject()); }

    @PostMapping("/partner/services")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<ServiceView> createService(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody CreateOffer body) {
        ServiceView v = service.createOffer(jwt.getSubject(), body);
        return ResponseEntity.status(HttpStatus.CREATED).location(URI.create("/api/v1/services/" + v.id())).body(v);
    }

    @PostMapping("/partner/services/{id}/deactivate")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView deactivateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.deactivateOffer(jwt.getSubject(), id); }

    @PutMapping("/partner/services/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView updateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody UpdateOffer body) { return service.updateOffer(jwt.getSubject(), id, body); }

    @PostMapping("/partner/services/{id}/activate")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceView activateService(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.activateOffer(jwt.getSubject(), id); }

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
}
