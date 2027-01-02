package com.zangar.homeservices.reviews.application.client;

import com.zangar.homeservices.AfterCommit;
import com.zangar.homeservices.booking.application.BookingAccess;
import com.zangar.homeservices.booking.application.BookingRecords;
import com.zangar.homeservices.booking.application.Dtos.BookingView;
import com.zangar.homeservices.booking.application.Dtos.PhotoViewUrl;
import com.zangar.homeservices.media.application.SealedUploads;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.reviews.application.ReviewDtos.*;
import com.zangar.homeservices.reviews.application.ReviewReader;
import com.zangar.homeservices.reviews.infrastructure.ReviewPhotoRepository;
import com.zangar.homeservices.reviews.infrastructure.ReviewRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** The customer's review of a completed order, its photos, and their list of reviews. Scoped to the token subject. */
@Service
public class ClientReviewService {
    private static final Logger log = LoggerFactory.getLogger(ClientReviewService.class);
    static final int MAX_REVIEW_PHOTOS = 5;
    static final Duration RESERVATION_TTL = Duration.ofHours(24);

    private final BookingRecords bookings;
    private final ReviewRepository reviews;
    private final ReviewPhotoRepository photos;
    private final ReviewReader reader;
    private final PhotoStorage storage;
    private final SealedUploads uploads;
    private final Clock clock;

    ClientReviewService(BookingRecords bookings, ReviewRepository reviews, ReviewPhotoRepository photos, ReviewReader reader,
                        PhotoStorage storage, Clock clock, SealedUploads uploads) {
        this.uploads = uploads;
        this.bookings = bookings;
        this.reviews = reviews;
        this.photos = photos;
        this.reader = reader;
        this.storage = storage;
        this.clock = clock;
    }

    public MyReviews mine(String consumer) {
        return new MyReviews(reviews.ofConsumer(consumer));
    }

    /**
     * One review per completed order of this customer. The order row is locked, so two concurrent submissions cannot both pass the check;
     * the unique index on the booking is the final guard. Photos are attached atomically with the review: if any is missing, foreign or
     * already used, nothing is kept.
     */
    @Transactional
    public ReviewView submitReview(String consumer, UUID id, SubmitReview req) {
        bookings.lock(id);
        BookingView b = bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        if (!"completed".equals(b.status())) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "Only a completed job can be reviewed");
        }
        String comment = req.comment() == null || req.comment().isBlank() ? null : req.comment().strip();
        if (comment != null && comment.codePointCount(0, comment.length()) > 500) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "The comment is at most 500 characters");
        }
        List<UUID> photoIds = req.photoIds() == null ? List.of() : req.photoIds().stream().distinct().toList();
        if (req.photoIds() != null && photoIds.size() != req.photoIds().size()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is listed twice");
        }
        UUID reviewId = UUID.randomUUID();
        try {
            reviews.insertReview(reviewId, id, consumer, req.rating(), comment, Boolean.TRUE.equals(req.punctual()),
                    Boolean.TRUE.equals(req.quality()), Boolean.TRUE.equals(req.tidy()));
        } catch (DuplicateKeyException e) {
            throw new ApiException(HttpStatus.CONFLICT, "already_reviewed", "This job already has a review");
        }
        if (!photos.attachPhotos(consumer, reviewId, photoIds)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_photos", "A photo is missing, not uploaded or already used");
        }
        bookings.addEvent(id, "consumer", consumer, "review", b.status(), b.status(), null);
        return reader.reviewWithPhotos(id).orElseThrow();
    }

    public ReviewView consumerReview(String consumer, UUID id) {
        bookings.consumerBooking(consumer, id).orElseThrow(BookingAccess::notFound);
        return reader.reviewWithPhotos(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "No review yet"));
    }

    // ---- review photos --------------------------------------------------------------------------------------------------

    private static ApiException photoNotFound() { return new ApiException(HttpStatus.NOT_FOUND, "photo_not_found", "Photo not found"); }

    /** Reserves a photo and returns the upload URL; nothing is stored when no provider is configured (503). */
    @Transactional
    public ReviewPhotoUpload requestPhoto(String owner, RequestReviewPhoto req) {
        photos.lockOwner(owner);
        for (var stale : photos.stalePhotos(owner, clock.instant().minus(RESERVATION_TTL))) {
            if (photos.deleteOpenPhoto(owner, stale.id())) removeObject(stale.storageKey(), stale.id());
        }
        if (photos.openPhotos(owner) >= MAX_REVIEW_PHOTOS) {
            throw new ApiException(HttpStatus.CONFLICT, "photo_limit", "At most " + MAX_REVIEW_PHOTOS + " photos per review");
        }
        UUID id = UUID.randomUUID();
        String key = "review-photos/" + id;
        PhotoStorage.UploadTarget target = storage.prepareUpload(key, req.contentType(), req.sizeBytes());
        photos.insertPhoto(id, owner, req.contentType(), req.sizeBytes(), key);
        return new ReviewPhotoUpload(ReviewPhotoRepository.view(photos.photo(id).orElseThrow()), target.url(), target.expiresAt().toString());
    }

    /**
     * Becomes `uploaded` only after storage holds an object of the announced size and image type. Idempotent.
     * Not transactional: copying the image must not hold a pooled connection; the one write is conditional on `requested`.
     */
    public ReviewPhotoView confirmPhoto(String owner, UUID id) {
        var p = photos.ownPhoto(owner, id).orElseThrow(ClientReviewService::photoNotFound);
        if (!"uploaded".equals(p.status())) {
            String key = uploads.seal(p.storageKey(), p.contentType(), p.sizeBytes());
            if (key == null) {
                throw new ApiException(HttpStatus.CONFLICT, "not_uploaded", "The file has not reached storage yet");
            }
            photos.markPhotoUploaded(id, key);
            if (photos.photo(id).isEmpty()) uploads.forget(key); // removed meanwhile
        }
        return ReviewPhotoRepository.view(photos.photo(id).orElseThrow(ClientReviewService::photoNotFound));
    }

    /** Removes an unattached photo (row and object). Idempotent; a photo of a published review is refused. */
    @Transactional
    public void deletePhoto(String owner, UUID id) {
        var own = photos.ownPhoto(owner, id);
        if (own.isEmpty()) return;
        if (own.get().reviewId() != null) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The photo already belongs to a review");
        }
        if (photos.deleteOpenPhoto(owner, id)) {
            removeObject(own.get().storageKey(), id);
        } else if (photos.photo(id).map(x -> x.reviewId() != null).orElse(false)) {
            throw new ApiException(HttpStatus.CONFLICT, "invalid_state", "The photo already belongs to a review");
        }
    }

    private void removeObject(String key, UUID id) {
        AfterCommit.run(() -> {
            try {
                storage.deletePhoto(key);
            } catch (RuntimeException e) {
                log.warn("could not remove abandoned review photo object"); // the row is gone; a leftover object is never served
            }
        });
    }

    /** The owner's own photo while it is still unattached (the preview before sending). */
    public PhotoViewUrl ownPhotoUrl(String owner, UUID id) {
        var p = photos.ownPhoto(owner, id).filter(x -> "uploaded".equals(x.status())).orElseThrow(ClientReviewService::photoNotFound);
        return view(p.storageKey());
    }

    /** A photo of the customer's review of this order. */
    public PhotoViewUrl reviewPhotoUrl(String consumer, UUID bookingId, UUID photoId) {
        bookings.consumerBooking(consumer, bookingId).orElseThrow(BookingAccess::notFound);
        var review = reader.review(bookingId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "No review yet"));
        var p = photos.photoOfReview(review.id(), photoId).orElseThrow(ClientReviewService::photoNotFound);
        return view(p.storageKey());
    }

    private PhotoViewUrl view(String key) {
        PhotoStorage.UploadTarget t = storage.viewUrl(key);
        return new PhotoViewUrl(t.url(), t.expiresAt().toString());
    }
}
