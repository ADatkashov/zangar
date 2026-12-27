package com.zangar.homeservices.booking.api.pro;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.OrderProblemPhotos;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The customer's problem photos of the specialist's jobs. */
@RestController
@RequestMapping("/api/v1")
class ProProblemPhotoController {
    private final OrderProblemPhotos photos;

    ProProblemPhotoController(OrderProblemPhotos photos) {
        this.photos = photos;
    }

    @GetMapping("/pro/jobs/{id}/problem-photos")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProblemPhotoView> proPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return photos.proPhotos(jwt.getSubject(), id); }

    @GetMapping("/pro/jobs/{id}/problem-photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    PhotoViewUrl proPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return photos.proPhotoUrl(jwt.getSubject(), id, photoId);
    }
}
