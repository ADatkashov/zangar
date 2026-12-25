package com.zangar.homeservices.reviews.api;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.reviews.application.ControlReviewDtos.*;
import com.zangar.homeservices.reviews.application.ControlReviewService;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.ActiveInput;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.Profile;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.ProfileInput;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileService;
import jakarta.validation.Valid;
import java.net.URI;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control reviews (079 complaints, 080 analytics, reply threads) and specialist profile (028), plus the Business complaint intake. */
@RestController
@RequestMapping("/api/v1")
class ControlReviewInsightsController {
    private final ControlReviewService reviews;
    private final ControlSpecialistProfileService profiles;
    private final JdbcClient jdbc;

    ControlReviewInsightsController(ControlReviewService reviews, ControlSpecialistProfileService profiles, JdbcClient jdbc) {
        this.reviews = reviews;
        this.profiles = profiles;
        this.jdbc = jdbc;
    }

    @PostMapping("/partner/reviews/{id}/complaints")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Complaint> file(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody ComplaintInput body) {
        UUID partner = PartnerAccess.require(jdbc, jwt.getSubject(), Permission.DISPUTES_WRITE);
        Complaint c = reviews.file(partner, jwt.getSubject(), id, body);
        return ResponseEntity.status(HttpStatus.CREATED).location(URI.create("/api/v1/partner/reviews/" + id + "/complaints")).body(c);
    }

    @GetMapping("/control/review-complaints")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ComplaintPage complaints(@RequestParam(required = false) String status, @RequestParam(required = false) String reason,
                             @RequestParam(required = false) String priority, @RequestParam(defaultValue = "") String q,
                             @RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                             @RequestParam(defaultValue = "20") int limit, @RequestParam(defaultValue = "0") int offset) {
        return reviews.complaints(status, reason, priority, q, from, to, limit, offset);
    }

    @PostMapping("/control/review-complaints/{id}/decision")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Complaint decide(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ComplaintDecision body) {
        return reviews.decide(actor, id, body);
    }

    @GetMapping("/control/reviews/{id}/replies")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<Reply> replies(@PathVariable UUID id) {
        return reviews.replies(id);
    }

    @PostMapping("/control/reviews/{id}/replies")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<Reply> reply(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ReplyInput body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(reviews.reply(actor, id, body.body()));
    }

    @GetMapping("/control/reviews/analytics")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Analytics analytics(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to,
                        @RequestParam(required = false) String city, @RequestParam(required = false) UUID categoryId,
                        @RequestParam(defaultValue = "20") int minReviews, @RequestParam(defaultValue = "5") int top) {
        return reviews.analytics(from, to, city, categoryId, minReviews, top);
    }

    @GetMapping("/control/specialists/{id}/profile")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Profile profile(@PathVariable UUID id) {
        return profiles.profile(id);
    }

    @PutMapping("/control/specialists/{id}/profile")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Profile edit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ProfileInput body) {
        return profiles.edit(actor, id, body);
    }

    @PutMapping("/control/specialists/{id}/active")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Profile setActive(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody ActiveInput body) {
        return profiles.setActive(actor, id, body.active());
    }
}
