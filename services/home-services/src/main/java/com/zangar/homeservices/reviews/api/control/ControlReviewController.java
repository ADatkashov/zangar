package com.zangar.homeservices.reviews.api.control;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.reviews.application.ReviewModerationDtos.*;
import com.zangar.homeservices.reviews.application.control.ReviewModerationService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.UUID;
import org.springframework.http.CacheControl;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control-only review moderation, separate from consumer catalog access. */
@RestController
@RequestMapping("/api/v1")
class ControlReviewController {
    private static final String DISPUTES_RESOLVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'DISPUTES_RESOLVE')";
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final ReviewModerationService service;

    ControlReviewController(ReviewModerationService service) {
        this.service = service;
    }

    @GetMapping("/control/reviews/summary")
    @PreAuthorize(ORDERS_READ)
    ReviewSummary reviewSummary() {
        return service.summary();
    }

    @GetMapping("/control/reviews")
    @PreAuthorize(ORDERS_READ)
    List<ControlReview> controlReviews(@RequestParam(required = false) Boolean published,
                                       @RequestParam(required = false) Integer rating,
                                       @RequestParam(defaultValue = "") String q,
                                       @RequestParam(required = false) java.time.OffsetDateTime from,
                                       @RequestParam(required = false) java.time.OffsetDateTime to,
                                       @RequestParam(required = false) UUID offerId,
                                       @RequestParam(required = false) UUID specialistId,
                                       @RequestParam(required = false) UUID partnerId,
                                       @RequestParam(defaultValue = "200") int limit,
                                       @RequestParam(defaultValue = "0") int offset,
                                       @RequestParam(required = false) String state) {
        return service.list(published, rating, q, from, to, offerId, specialistId, partnerId, limit, offset, state);
    }

    @GetMapping("/control/reviews/{id}")
    @PreAuthorize(ORDERS_READ)
    ControlReviewDetail controlReview(@PathVariable UUID id) {
        return service.detail(id);
    }

    record Publication(@NotNull Boolean published, @jakarta.validation.constraints.Size(max = 300) String reason) {}

    @PutMapping("/control/reviews/{id}/publication")
    @PreAuthorize(DISPUTES_RESOLVE)
    ResponseEntity<Void> publishReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                       @Valid @RequestBody Publication publication) {
        service.publish(jwt.getSubject(), id, publication.published(), publication.reason());
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/control/reviews/{id}/photos/{photoId}/view")
    @PreAuthorize(ORDERS_READ)
    ResponseEntity<PhotoViewUrl> controlReviewPhoto(@PathVariable UUID id, @PathVariable UUID photoId) {
        return ResponseEntity.ok().cacheControl(CacheControl.noStore())
                .body(service.photo(id, photoId));
    }
}
