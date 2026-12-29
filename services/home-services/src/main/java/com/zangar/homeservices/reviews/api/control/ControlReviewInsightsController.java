package com.zangar.homeservices.reviews.api.control;

import com.zangar.homeservices.reviews.application.ControlReviewDtos.*;
import com.zangar.homeservices.reviews.application.control.ControlReviewService;
import jakarta.validation.Valid;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control review complaints (079), analytics (080) and reply threads. */
@RestController
@RequestMapping("/api/v1")
class ControlReviewInsightsController {
    private static final String DISPUTES_RESOLVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'DISPUTES_RESOLVE')";
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";

    private final ControlReviewService reviews;

    ControlReviewInsightsController(ControlReviewService reviews) {
        this.reviews = reviews;
    }

    @GetMapping("/control/review-complaints")
    @PreAuthorize(ORDERS_READ)
    ComplaintPage complaints(@RequestParam(required = false) String status, @RequestParam(required = false) String reason,
                             @RequestParam(required = false) String priority, @RequestParam(defaultValue = "") String q,
                             @RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                             @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return reviews.complaints(status, reason, priority, q, from, to, limit, offset);
    }

    @PostMapping("/control/review-complaints/{id}/decision")
    @PreAuthorize(DISPUTES_RESOLVE)
    Complaint decide(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ComplaintDecision body) {
        return reviews.decide(actor, id, body);
    }

    @GetMapping("/control/reviews/{id}/replies")
    @PreAuthorize(ORDERS_READ)
    List<Reply> replies(@PathVariable UUID id) {
        return reviews.replies(id);
    }

    @PostMapping("/control/reviews/{id}/replies")
    @PreAuthorize(DISPUTES_RESOLVE)
    ResponseEntity<Reply> reply(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ReplyInput body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(reviews.reply(actor, id, body.body()));
    }

    @GetMapping("/control/reviews/analytics")
    @PreAuthorize(ORDERS_READ)
    Analytics analytics(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                        @RequestParam(required = false) String city, @RequestParam(required = false) UUID categoryId,
                        @RequestParam(defaultValue = "20") int minReviews, @RequestParam(defaultValue = "5") int top) {
        return reviews.analytics(from, to, city, categoryId, minReviews, top);
    }
}
