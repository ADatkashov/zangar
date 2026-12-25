package com.zangar.homeservices.reviews.api.pro;

import com.zangar.homeservices.reviews.application.ReviewDtos.ProReviewView;
import com.zangar.homeservices.reviews.application.ReviewReader;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Reviews of the calling specialist's jobs. */
@RestController
@RequestMapping("/api/v1")
class ProReviewController {
    private final ReviewReader reviews;
    private final SpecialistAccess specialists;

    ProReviewController(ReviewReader reviews, SpecialistAccess specialists) {
        this.reviews = reviews;
        this.specialists = specialists;
    }

    @GetMapping("/pro/reviews")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProReviewView> proReviews(@AuthenticationPrincipal Jwt jwt) { return reviews.ofSpecialist(specialists.specialist(jwt.getSubject())); }
}
