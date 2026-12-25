package com.zangar.homeservices.support.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** A support request as written and read by every role. */
public final class SupportModels {
    private SupportModels() {}

    public record SupportView(UUID id, String category, UUID bookingId, String message, String status, String reply, OffsetDateTime createdAt, OffsetDateTime repliedAt) {}

    /** Control queue row: the request plus its linked order context. No consumer identity is exposed. */
    public record ControlSupportView(UUID id, String category, UUID bookingId, String message, String status, String reply,
                              OffsetDateTime createdAt, OffsetDateTime repliedAt, String orderNumber, String serviceTitle,
                              String partnerName, String specialistName, OffsetDateTime slot) {}

    public record SupportInput(@NotBlank @Pattern(regexp = "order|payment|app|other") String category, UUID bookingId, @NotBlank @Size(min = 5, max = 1000) String message,
                        @Size(max = 5) List<@NotNull UUID> photoIds) {}
}
