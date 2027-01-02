package com.zangar.homeservices.reviews.application.control;

import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.reviews.application.ReviewModerationDtos.*;
import com.zangar.homeservices.reviews.infrastructure.ReviewModerationRepository;
import com.zangar.homeservices.reviews.infrastructure.ReviewPhotoRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;

/** Control's review moderation: the queue, one review and whether it is published. */
@Service
public class ReviewModerationService {
    private final ReviewModerationRepository repo;
    private final ReviewPhotoRepository photos;
    private final PhotoStorage storage;

    ReviewModerationService(ReviewModerationRepository repo, ReviewPhotoRepository photos, PhotoStorage storage) {
        this.repo = repo;
        this.photos = photos;
        this.storage = storage;
    }

    private static ApiException reviewNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found");
    }

    @Transactional(readOnly = true)
    public ReviewSummary summary() {
        return repo.summary();
    }

    @Transactional(readOnly = true)
    public List<ControlReview> list(Boolean published, Integer rating, String q, OffsetDateTime from, OffsetDateTime to,
                                    UUID offerId, UUID specialistId, UUID partnerId, int limit, int offset,
                                    String state) {
        if ((rating != null && (rating < 1 || rating > 5)) || q.length() > 120 || limit < 1 || limit > 200 || offset < 0
                || (state != null && !java.util.Set.of("pending", "hidden", "published").contains(state))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid review filters");
        }
        return repo.list(published, rating, q, from, to, offerId, specialistId, partnerId, limit, offset, state);
    }

    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ)
    public ControlReviewDetail detail(UUID id) {
        return repo.detail(id).orElseThrow(ReviewModerationService::reviewNotFound);
    }

    @Transactional
    public void publish(String actor, UUID id, boolean published, String reason) {
        boolean previous = repo.lockPublished(id).orElseThrow(ReviewModerationService::reviewNotFound);
        if (previous != published) {
            repo.setPublished(id, published, actor, reason);
        }
    }

    public PhotoViewUrl photo(UUID reviewId, UUID photoId) {
        var p = photos.photoOfReview(reviewId, photoId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"));
        PhotoStorage.UploadTarget t = storage.viewUrl(p.storageKey());
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
