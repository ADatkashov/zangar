package com.zangar.homeservices.catalog.api.business;

import com.zangar.homeservices.catalog.application.ImageUploads.*;
import com.zangar.homeservices.catalog.application.PartnerContent.*;
import com.zangar.homeservices.catalog.application.business.PartnerContentService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Content of the company's services (cover, gallery, texts, linked specialists) and the company logo. */
@RestController
@RequestMapping("/api/v1")
class BusinessServiceContentController {
    private final PartnerContentService service;

    BusinessServiceContentController(PartnerContentService service) {
        this.service = service;
    }

    @PostMapping("/partner/services/{id}/image")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload serviceImage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        return service.coverUpload(jwt.getSubject(), id, spec);
    }

    @PostMapping("/partner/services/{id}/image/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> confirmServiceImage(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        service.confirmCover(jwt.getSubject(), id, spec);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload galleryUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        return service.galleryUpload(jwt.getSubject(), id, spec);
    }

    /** The own gallery in display order: confirmed uploads only (a reservation alone never becomes a row). */
    @GetMapping("/partner/services/{id}/gallery")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<GalleryView> gallery(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.gallery(jwt.getSubject(), id);
    }

    /** Hides one gallery image without deleting it (the same soft-hide the catalog read side honours). Idempotent. */
    @DeleteMapping("/partner/services/{id}/gallery/{imageId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> galleryRemove(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID imageId) {
        service.hideImage(jwt.getSubject(), id, imageId);
        return ResponseEntity.noContent().build();
    }

    /** Idempotent per revision: confirming the same upload twice keeps one gallery row. New images go to the end of the gallery. */
    @PostMapping("/partner/services/{id}/gallery/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> galleryConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        service.confirmImage(jwt.getSubject(), id, spec);
        return ResponseEntity.noContent().build();
    }

    /** Full replacement of the localised content. Works are matched by position, so repeating the call changes nothing. */
    @PutMapping("/partner/services/{id}/content")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> content(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Content body) {
        service.setContent(jwt.getSubject(), id, body);
        return ResponseEntity.noContent().build();
    }

    /** Links one of the partner's own specialists to one of its services. Idempotent. */
    @PutMapping("/partner/services/{id}/specialists/{specialistId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> link(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID specialistId) {
        service.link(jwt.getSubject(), id, specialistId);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/partner/services/{id}/specialists/{specialistId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> unlink(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID specialistId) {
        service.unlink(jwt.getSubject(), id, specialistId);
        return ResponseEntity.noContent().build();
    }

    @PutMapping("/partner/specialists/{id}/profile")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> profile(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Profile body) {
        service.setProfile(jwt.getSubject(), id, body);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/partner/specialists/{id}/photo")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload photoUpload(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        return service.photoUpload(jwt.getSubject(), id, spec);
    }

    @PostMapping("/partner/specialists/{id}/photo/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> photoConfirm(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ImageSpec spec) {
        service.confirmPhoto(jwt.getSubject(), id, spec);
        return ResponseEntity.noContent().build();
    }

    @PostMapping("/partner/profile/logo")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ImageUpload logoUpload(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ImageSpec spec) {
        return service.logoUpload(jwt.getSubject(), spec);
    }

    @PostMapping("/partner/profile/logo/confirm")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> logoConfirm(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ImageSpec spec) {
        service.confirmLogo(jwt.getSubject(), spec);
        return ResponseEntity.noContent().build();
    }
}
