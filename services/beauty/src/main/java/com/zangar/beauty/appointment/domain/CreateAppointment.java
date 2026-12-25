package com.zangar.beauty.appointment.domain;

import java.time.OffsetDateTime;
import java.util.UUID;

public record CreateAppointment(UUID serviceId, UUID specialistId, OffsetDateTime slotStart) {}
