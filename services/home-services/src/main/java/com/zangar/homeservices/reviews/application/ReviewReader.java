package com.zangar.homeservices.reviews.application;

import com.zangar.homeservices.reviews.application.ReviewDtos.*;
import com.zangar.homeservices.reviews.infrastructure.ReviewPhotoRepository;
import com.zangar.homeservices.reviews.infrastructure.ReviewRepository;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Reading reviews; the caller has already authorised access to the order. */
@Component
public class ReviewReader {
    private final ReviewRepository reviews;
    private final ReviewPhotoRepository photos;

    ReviewReader(ReviewRepository reviews, ReviewPhotoRepository photos) {
        this.reviews = reviews;
        this.photos = photos;
    }

    /** The review without its photos, or empty. */
    public Optional<ReviewView> review(UUID booking) { return reviews.review(booking); }

    /** The review with its photos, or empty. */
    public Optional<ReviewView> reviewWithPhotos(UUID booking) {
        return reviews.review(booking).map(v -> new ReviewView(v.id(), v.bookingId(), v.rating(), v.comment(), v.createdAt(), v.criteria(),
                v.published(), ReviewPhotoRepository.photoViews(photos.photosOfReview(v.id()))));
    }

    /** Reviews of the specialist's jobs, newest first. */
    public List<ProReviewView> ofSpecialist(UUID specialistId) { return reviews.proReviews(specialistId); }
}
