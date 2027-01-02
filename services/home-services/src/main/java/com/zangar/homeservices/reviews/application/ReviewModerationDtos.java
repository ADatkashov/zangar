package com.zangar.homeservices.reviews.application;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** Reviews as Control moderates them; no consumer identity. */
public final class ReviewModerationDtos {
    private ReviewModerationDtos() {}

    /**
     * One review for Control moderation. No consumer identity is exposed (the consumer
     * subject stays in Keycloak); order number, service and partner give the context.
     */
    public record ControlReview(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName,
                         int rating, String comment, boolean punctual, boolean quality, boolean tidy,
                         boolean published, String createdAt, String state, String specialistName) {}

    public record ReviewSummary(long total, BigDecimal average, long positive, long neutral, long negative) {}

    public record ControlReviewPhoto(UUID id, long sizeBytes) {}

    public record ModerationEvent(boolean published, String createdAt, String reason) {}

    /** Full review with its order context for Control (slot 078); still no consumer identity. */
    public record ControlReviewDetail(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String partnerName,
                               int rating, String comment, boolean punctual, boolean quality, boolean tidy,
                               boolean published, String createdAt, String orderStatus, String slot,
                               String street, String apartment, List<ModerationEvent> moderationHistory, List<ControlReviewPhoto> photos,
                               String specialistName) {}
}
