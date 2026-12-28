package com.zangar.beauty.oversight.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

public record ControlSpecialist(
        UUID id, UUID partnerId, String name, boolean active, boolean available, boolean linked, boolean suspended,
        OffsetDateTime suspendedAt, String suspensionReason) {}
