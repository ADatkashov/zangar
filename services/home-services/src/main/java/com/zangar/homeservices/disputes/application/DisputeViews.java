package com.zangar.homeservices.disputes.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.util.UUID;

/** Disputes as each participant sees them. */
public final class DisputeViews {
    private DisputeViews() {}

    /** A dispute on one of the partner's bookings, newest first (no consumer identity). */
    public record PartnerDisputeView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, String reason,
                                     String description, String status, String resolution, String createdAt, String resolvedAt) {}

    /** A dispute on one of the calling specialist's jobs (no consumer identity). */
    public record ProDisputeView(UUID id, UUID bookingId, String orderNumber, String serviceTitle, String slot, String reason,
                                 String description, String status, String resolution, String createdAt, String resolvedAt) {}

    public record OpenDispute(@NotNull @Pattern(regexp = "price|quality|no_show|damage|other") String reason,
                              @NotBlank @Size(max = 1000) String description) {}

    public record ResolveDispute(@NotNull @Pattern(regexp = "resolved|rejected") String outcome, @NotBlank @Size(max = 1000) String resolution) {}

    public record DisputeView(UUID id, UUID bookingId, String reason, String description, String status, String resolution,
                              String createdAt, String resolvedAt, String openedBy) {}

    /**
     * Control's dispute queue row: the dispute plus its order context (all tenants).
     * No consumer identity is exposed; the client side of a dispute is read from its thread.
     */
    public record ControlDisputeView(UUID id, UUID bookingId, String reason, String description, String status, String resolution,
                                     String createdAt, String resolvedAt, String orderNumber, String serviceTitle,
                                     String partnerName, String specialistName, String priceType, Integer priceFrom,
                                     String currency, String slot, String completedAt) {}
}
