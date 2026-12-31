package com.zangar.homeservices.jobs.api.pro;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import com.zangar.homeservices.jobs.application.WorkPhotoService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Evidence photos of the job: pro endpoints. */
@RestController
@RequestMapping("/api/v1")
class ProWorkPhotoController {
    private final WorkPhotoService service;

    ProWorkPhotoController(WorkPhotoService service) {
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

    @GetMapping("/pro/jobs/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    PhotoViewUrl proPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.proPhotoUrl(jwt.getSubject(), id, photoId);
    }
}
