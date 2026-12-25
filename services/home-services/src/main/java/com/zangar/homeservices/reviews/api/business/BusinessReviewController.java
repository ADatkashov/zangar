package com.zangar.homeservices.reviews.api.business;

import com.zangar.homeservices.reviews.application.ControlReviewDtos.Complaint;
import com.zangar.homeservices.reviews.application.ControlReviewDtos.ComplaintInput;
import com.zangar.homeservices.reviews.application.ReviewDtos.ReviewView;
import com.zangar.homeservices.reviews.application.business.BusinessReviewService;
import jakarta.validation.Valid;
import java.net.URI;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Reviews of the company's orders and complaints about them. */
@RestController
@RequestMapping("/api/v1")
class BusinessReviewController {
    private final BusinessReviewService service;

    BusinessReviewController(BusinessReviewService service) {
        this.service = service;
    }

    @GetMapping("/partner/booking-requests/{id}/review")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ReviewView partnerReview(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.review(jwt.getSubject(), id); }

    @PostMapping("/partner/reviews/{id}/complaints")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Complaint> file(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ComplaintInput body) {
        Complaint c = service.file(jwt.getSubject(), id, body);
        return ResponseEntity.status(HttpStatus.CREATED).location(URI.create("/api/v1/partner/reviews/" + id + "/complaints")).body(c);
    }
}
