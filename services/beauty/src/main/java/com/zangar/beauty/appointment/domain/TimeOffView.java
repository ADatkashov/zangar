package com.zangar.beauty.appointment.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

public record TimeOffView(UUID id, UUID specialistId, OffsetDateTime startsAt, OffsetDateTime endsAt, String reason) {}
