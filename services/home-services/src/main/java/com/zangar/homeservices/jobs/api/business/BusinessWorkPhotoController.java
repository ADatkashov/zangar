package com.zangar.homeservices.jobs.api.business;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.jobs.application.JobDtos.*;
import com.zangar.homeservices.jobs.application.WorkPhotoService;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Evidence photos of the job: business endpoints. */
@RestController
@RequestMapping("/api/v1")
class BusinessWorkPhotoController {
    private final WorkPhotoService service;

    BusinessWorkPhotoController(WorkPhotoService service) {
        this.service = service;
    }

    @GetMapping("/partner/booking-requests/{id}/photos")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<PhotoView> partnerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.partnerPhotos(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PhotoViewUrl partnerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return service.partnerPhotoUrl(jwt.getSubject(), id, photoId);
    }
}
