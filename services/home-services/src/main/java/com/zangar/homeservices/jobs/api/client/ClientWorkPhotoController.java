package com.zangar.homeservices.jobs.api.client;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import com.zangar.homeservices.jobs.application.WorkPhotoService;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Evidence photos of the job: client endpoints. */
@RestController
@RequestMapping("/api/v1")
class ClientWorkPhotoController {
    private final WorkPhotoService service;

    ClientWorkPhotoController(WorkPhotoService service) {
        this.service = service;
    }

    @GetMapping("/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    List<PhotoView> consumerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.consumerPhotos(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl consumerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.consumerPhotoUrl(jwt.getSubject(), id, photoId);
    }
}
