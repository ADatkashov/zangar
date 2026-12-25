package com.zangar.beauty.notifications.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

public record Item(
        long id,
        UUID appointmentId,
        String appointmentNumber,
        String serviceTitle,
        String action,
        String status,
        OffsetDateTime at,
        boolean read,
        String detail) {}
