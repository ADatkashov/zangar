package com.zangar.homeservices.catalog.api.control;

import com.zangar.homeservices.catalog.application.CatalogFlags.*;
import com.zangar.homeservices.catalog.application.ImageUploads.*;
import com.zangar.homeservices.catalog.application.control.ControlCatalogMediaService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Banner and category images, featured services and specialist verification. */
@RestController
@RequestMapping("/api/v1")
class ControlCatalogMediaController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";
private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";

    private final ControlCatalogMediaService service;

    ControlCatalogMediaController(ControlCatalogMediaService service) {
        this.service = service;
    }

    @PostMapping("/control/banners/{id}/image")
    @PreAuthorize(MARKETING_WRITE)
    ImageUpload bannerImage(@PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        return service.bannerUpload(id, spec);
    }

    @PostMapping("/control/banners/{id}/image/confirm")
    @PreAuthorize(MARKETING_WRITE)
    ResponseEntity<Void> confirmBannerImage(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        service.confirmBanner(actor, id, spec);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/control/categories/{id}/image")
    @PreAuthorize(CATALOG_WRITE)
    ImageUpload categoryImage(@PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        return service.categoryUpload(id, spec);
    }

    @PostMapping("/control/categories/{id}/image/confirm")
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<Void> confirmCategoryImage(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        service.confirmCategory(actor, id, spec);
        return ResponseEntity.noContent().build();
    }

    /** Control curates which services lead the Home "popular" list. Idempotent. */
    @PutMapping("/control/services/{id}/featured")
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<Void> setFeatured(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody Featured body) {
        service.setFeatured(actor, id, body.featured());
        return ResponseEntity.noContent().build();
    }

    /** Only Control can mark a specialist's profile as verified. Idempotent. */
    @PutMapping("/control/specialists/{id}/verification")
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<Void> verify(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody Verification body) {
        service.verify(actor, id, body.verified());
        return ResponseEntity.noContent().build();
    }

    /**
     * Only Control can temporarily restrict a specialist account (ref 8, ADR-011): every Pro
     * endpoint except support answers 403 account_restricted while set. Idempotent; distinct
     * from the company's own deactivation (active=false).
     */
    @PutMapping("/control/specialists/{id}/restriction")
    @PreAuthorize(CATALOG_WRITE)
    ResponseEntity<Void> restrict(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody Restriction body) {
        service.restrict(actor, id, body.restricted());
        return ResponseEntity.noContent().build();
    }
}
