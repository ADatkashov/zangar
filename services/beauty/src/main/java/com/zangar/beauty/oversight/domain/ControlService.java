package com.zangar.beauty.oversight.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

public record ControlService(
        UUID id, UUID partnerId, String title, String categoryCode, String priceType, int priceFromTenge, String currency,
        int durationMinutes, boolean active, boolean suspended, OffsetDateTime suspendedAt, String suspensionReason) {}
