package com.zangar.homeservices.booking;

import com.zangar.homeservices.booking.Dtos.*;
import jakarta.validation.Valid;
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
class WorkPhotoController {
    private final WorkPhotoService service;

    WorkPhotoController(WorkPhotoService service) {
        this.service = service;
    }

    @PostMapping("/pro/jobs/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<PhotoUpload> requestPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody RequestPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.requestPhoto(jwt.getSubject(), id, body));
    }

    @PostMapping("/pro/jobs/{id}/photos/{photoId}/confirm")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    PhotoView confirmPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.confirmPhoto(jwt.getSubject(), id, photoId);
    }

    @DeleteMapping("/pro/jobs/{id}/photos/{photoId}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<Void> deletePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        service.deletePhoto(jwt.getSubject(), id, photoId);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/pro/jobs/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<PhotoView> proPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proPhotos(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<PhotoView> consumerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerPhotos(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PhotoView> partnerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerPhotos(jwt.getSubject(), id); }

    @GetMapping("/pro/jobs/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    PhotoViewUrl proPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.proPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl consumerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.consumerPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/partner/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PhotoViewUrl partnerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.partnerPhotoUrl(jwt.getSubject(), id, photoId);
    }

    @GetMapping("/control/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<PhotoView> controlPhotos(@PathVariable UUID id) { return service.controlPhotos(id); }

    @GetMapping("/control/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PhotoViewUrl controlPhotoUrl(@PathVariable UUID id, @PathVariable UUID photoId) { return service.controlPhotoUrl(id, photoId); }
}
