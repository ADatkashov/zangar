package com.zangar.beauty.appointment.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

public record ReviewView(
        UUID id,
        UUID appointmentId,
        String appointmentNumber,
        String serviceTitle,
        UUID partnerId,
        String partnerName,
        UUID specialistId,
        String specialistName,
        int rating,
        Boolean punctual,
        Boolean quality,
        Boolean tidy,
        String comment,
        boolean published,
        OffsetDateTime createdAt,
        OffsetDateTime publishedAt) {}
