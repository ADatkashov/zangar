package com.zangar.beauty.appointment.domain;

import java.time.OffsetDateTime;

/** One step of a visit without the identity of who made it. detail is only the new start of a reschedule. */
public record AppointmentHistoryEntry(
        String actorRole, String action, String fromStatus, String toStatus, String detail, OffsetDateTime at) {}
