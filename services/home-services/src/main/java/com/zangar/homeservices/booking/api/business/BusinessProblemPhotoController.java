package com.zangar.homeservices.booking.api.business;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.OrderProblemPhotos;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The customer's problem photos of the company's orders. */
@RestController
@RequestMapping("/api/v1")
class BusinessProblemPhotoController {
    private final OrderProblemPhotos photos;

    BusinessProblemPhotoController(OrderProblemPhotos photos) {
        this.photos = photos;
    }

    @GetMapping("/partner/booking-requests/{id}/problem-photos")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<ProblemPhotoView> partnerPhotos(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return photos.partnerPhotos(jwt.getSubject(), id); }

    @GetMapping("/partner/booking-requests/{id}/problem-photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PhotoViewUrl partnerPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return photos.partnerPhotoUrl(jwt.getSubject(), id, photoId);
    }
}
