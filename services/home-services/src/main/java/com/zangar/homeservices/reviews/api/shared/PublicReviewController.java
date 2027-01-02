package com.zangar.homeservices.reviews.api.shared;

import com.zangar.homeservices.reviews.application.PublicReviewViews.PublicReviewPage;
import com.zangar.homeservices.reviews.application.PublicReviews;
import java.util.UUID;
import org.springframework.web.bind.annotation.*;

/** Published reviews of a catalog service or a master. Public guest reads. */
@RestController
@RequestMapping("/api/v1/me/catalog")
class PublicReviewController {
    private final PublicReviews reviews;

    PublicReviewController(PublicReviews reviews) {
        this.reviews = reviews;
    }

    @GetMapping("/services/{id}/reviews")
    PublicReviewPage serviceReviews(@PathVariable UUID id, @RequestParam(defaultValue = "0") int page,
                                    @RequestParam(defaultValue = "20") int size) {
        return reviews.ofService(id, page, size);
    }

    @GetMapping("/masters/{id}/reviews")
    PublicReviewPage masterReviews(@PathVariable UUID id, @RequestParam(defaultValue = "0") int page,
                                   @RequestParam(defaultValue = "20") int size) {
        return reviews.ofMaster(id, page, size);
    }
}
