package com.zangar.homeservices.specialists.application;

import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Control's specialist profile (028): contact, status flags, activity counters from real orders and documents. */
public final class ControlSpecialistProfileDtos {
    private ControlSpecialistProfileDtos() {}

    public record Document(UUID id, String kind, String status, OffsetDateTime createdAt, OffsetDateTime decidedAt) {}

    /** {@code successPercent} = completed / (completed + cancelled) of finished orders; null without finished orders. */
    public record Profile(UUID id, String name, String phone, String specialtyRu, String specialtyKk, String specialtyEn,
                   Integer experienceYears, UUID partnerId, String partnerName, String city, boolean active, boolean verified,
                   boolean restricted, boolean available, OffsetDateTime createdAt, OffsetDateTime lastActivityAt,
                   long orders, long completed, long cancelled, Integer successPercent, BigDecimal rating, long reviews,
                   List<Document> documents) {}

    public record ProfileInput(@NotBlank @Size(max = 120) String name, @Size(max = 80) String specialtyRu,
                        @Size(max = 80) String specialtyKk, @Size(max = 80) String specialtyEn,
                        @Min(0) @Max(60) Integer experienceYears) {}

    public record ActiveInput(@NotNull Boolean active) {}
}
