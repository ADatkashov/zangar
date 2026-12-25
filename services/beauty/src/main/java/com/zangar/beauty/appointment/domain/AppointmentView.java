package com.zangar.beauty.appointment.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

public record AppointmentView(
        UUID id,
        String appointmentNumber,
        String status,
        UUID serviceId,
        String serviceTitle,
        UUID partnerId,
        String partnerName,
        String city,
        UUID specialistId,
        String specialistName,
        String priceType,
        int priceFromTenge,
        String currency,
        int durationMinutes,
        int bufferMinutes,
        OffsetDateTime slotStart,
        OffsetDateTime slotEnd,
        int version,
        OffsetDateTime createdAt,
        OffsetDateTime updatedAt,
        OffsetDateTime completionConfirmedAt,
        String consumerCancelReason) {}
