package com.zangar.homeservices.disputes.application;

import com.zangar.homeservices.catalog.application.OfferDtos.Addon;
import jakarta.validation.constraints.DecimalMax;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public final class DisputeViews {
    private DisputeViews() {}

    /** A dispute on one of the partner's bookings, newest first (no consumer identity). */
    public record PartnerDisputeView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, String reason,
                                     String description, String status, String resolution, String createdAt, String resolvedAt) {}

    /** A dispute on one of the calling specialist's jobs (no consumer identity). */
    public record ProDisputeView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, String reason,
                                 String description, String status, String resolution, String createdAt, String resolvedAt) {}
}
