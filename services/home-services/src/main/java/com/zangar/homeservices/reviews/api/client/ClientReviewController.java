package com.zangar.homeservices.reviews.api.client;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.reviews.application.ReviewDtos.*;
import com.zangar.homeservices.reviews.application.client.ClientReviewService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The customer's reviews and review photos. Identity comes only from the token; every call is scoped to it. */
@RestController
@RequestMapping("/api/v1")
class ClientReviewController {
    private final ClientReviewService reviews;

    ClientReviewController(ClientReviewService reviews) {
        this.reviews = reviews;
    }

    @GetMapping("/me/reviews")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    MyReviews reviews(@AuthenticationPrincipal Jwt jwt) {
        return reviews.mine(jwt.getSubject());
    }

    @PostMapping("/booking-requests/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ReviewView> submitReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SubmitReview body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(reviews.submitReview(jwt.getSubject(), id, body));
    }

    @GetMapping("/booking-requests/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ReviewView consumerReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return reviews.consumerReview(jwt.getSubject(), id); }

    @PostMapping("/me/review-photos")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<ReviewPhotoUpload> requestPhoto(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody RequestReviewPhoto body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(reviews.requestPhoto(jwt.getSubject(), body));
    }

    @PostMapping("/me/review-photos/{id}/confirm")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ReviewPhotoView confirmPhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return reviews.confirmPhoto(jwt.getSubject(), id); }

    @DeleteMapping("/me/review-photos/{id}")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ResponseEntity<Void> deletePhoto(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        reviews.deletePhoto(jwt.getSubject(), id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/me/review-photos/{id}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl ownPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return reviews.ownPhotoUrl(jwt.getSubject(), id); }

    @GetMapping("/booking-requests/{id}/review/photos/{photoId}/view")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    PhotoViewUrl reviewPhotoUrl(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID photoId) {
        return reviews.reviewPhotoUrl(jwt.getSubject(), id, photoId);
    }
}
