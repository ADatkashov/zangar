package com.zangar.homeservices.control;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.UUID;

/** Control specialist onboarding queue (slot 027) and specialist services (slot 032). */
final class ControlSpecialistDtos {
    private ControlSpecialistDtos() {}

    record RequestCounts(long created, long inReview, long approved, long rejected) {}

    record ConnectionRequest(UUID id, UUID specialistId, String name, String phone, String specialtyRu, String specialtyKk,
                             String specialtyEn, UUID partnerId, String partnerName, String city, String status, String reason,
                             OffsetDateTime createdAt, OffsetDateTime decidedAt) {}

    record ConnectionRequestPage(long total, RequestCounts counts, java.util.List<ConnectionRequest> items) {}

    /** {@code reason} is required to reject and is shown to nobody but Control. */
    record DecisionInput(@NotBlank @Pattern(regexp = "in_review|approved|rejected") String decision,
                         @Size(max = 500) String reason) {}

    record SpecialistService(UUID offerId, String title, UUID categoryId, String categoryTitleRu, String categoryTitleKk,
                             String categoryTitleEn, UUID specialistId, String specialistName, boolean specialistVerified,
                             BigDecimal rating, long reviews, int priceFrom, String currency, int durationMinutes,
                             String status) {}

    record LinkInput(@NotNull Boolean active) {}
}
