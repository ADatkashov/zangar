package com.zangar.homeservices.reviews.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

/** The review of an order as the customer, the company and the specialist see it. */
public final class ReviewDtos {
    private ReviewDtos() {}

    /** A customer's review of one of the calling specialist's completed jobs. */
    public record ProReviewView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, int rating,
                                String comment, Boolean punctual, Boolean quality, Boolean tidy, boolean published, String createdAt) {}

    /**
     * One review per order. The comment is at most 500 characters; the three criteria are independent and default to "not selected";
     * {@code photoIds} are the customer's own uploaded review photos (at most five).
     */
    public record SubmitReview(@NotNull @Min(1) @Max(5) Integer rating, @Size(max = 500) String comment, Boolean punctual,
                               Boolean quality, Boolean tidy, @Size(max = 5) List<@NotNull UUID> photoIds) {}

    /** The customer's review. {@code published} is Control's decision: only published reviews count in public ratings. */
    public record ReviewView(UUID id, UUID bookingId, int rating, String comment, String createdAt, ReviewCriteria criteria,
                             boolean published, List<ReviewPhotoView> photos) {}

    public record ReviewCriteria(boolean punctual, boolean quality, boolean tidy) {}

    public record ReviewPhotoView(UUID id, String contentType, int sizeBytes, String status, String createdAt) {}

    public record ReviewPhotoUpload(ReviewPhotoView photo, String uploadUrl, String expiresAt) {}

    public record RequestReviewPhoto(@NotBlank @Pattern(regexp = "image/jpeg|image/png|image/webp") String contentType,
                                     @NotNull @Min(1) @Max(10485760) Integer sizeBytes) {}

    public record MyReview(UUID orderId, String orderNumber, String serviceTitle, String performerName, int rating, String comment,
                    String createdAt, String state, String reply) {}

    public record MyReviews(List<MyReview> items) {}
}
