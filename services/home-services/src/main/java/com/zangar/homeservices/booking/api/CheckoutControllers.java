package com.zangar.homeservices.booking.api;

import com.zangar.homeservices.booking.application.CheckoutService;
import com.zangar.homeservices.booking.application.Dtos.*;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;
import tools.jackson.databind.JsonNode;

/** Customer-side checkout support: problem photos and the unfinished checkout. Identity comes only from the token. */
@RestController
@RequestMapping("/api/v1")
class CheckoutControllers {
    private final CheckoutService service;

    CheckoutControllers(CheckoutService service) { this.service = service; }

    @PostMapping("/me/order-photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<OrderPhotoUpload> requestPhoto(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody RequestOrderPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.requestPhoto(jwt.getSubject(), body));
    }

    @PostMapping("/me/order-photos/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ProblemPhotoView confirmPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.confirmPhoto(jwt.getSubject(), id); }

    @DeleteMapping("/me/order-photos/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> deletePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.deletePhoto(jwt.getSubject(), id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me/order-photos/{id}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl ownPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.ownPhotoUrl(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/problem-photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<ProblemPhotoView> consumerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerPhotos(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/problem-photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl consumerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.consumerPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/partner/booking-requests/{id}/problem-photos")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ProblemPhotoView> partnerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerPhotos(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/problem-photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PhotoViewUrl partnerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.partnerPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/pro/jobs/{id}/problem-photos")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProblemPhotoView> proPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proPhotos(jwt.getSubject(), id); }

    @GetMapping("/pro/jobs/{id}/problem-photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    PhotoViewUrl proPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.proPhotoUrl(jwt.getSubject(), id, photoId);
    }

    /** The saved checkout of this customer for the service; 204 when there is none. */
    @GetMapping("/me/order-drafts/{serviceId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<JsonNode> draft(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId) {
        JsonNode d = service.draft(jwt.getSubject(), serviceId);
        return d == null ? ResponseEntity.noContent().build() : ResponseEntity.ok(d);
    }

    @PutMapping("/me/order-drafts/{serviceId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> putDraft(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId, @RequestBody JsonNode body) {
        service.putDraft(jwt.getSubject(), serviceId, body);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/me/order-drafts/{serviceId}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> deleteDraft(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID serviceId) {
        service.deleteDraft(jwt.getSubject(), serviceId);
        return ResponseEntity.noContent().build();
    }
}
