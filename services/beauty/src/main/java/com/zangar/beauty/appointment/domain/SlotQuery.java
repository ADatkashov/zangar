package com.zangar.beauty.appointment.domain;

import java.time.ZoneId;
import java.util.List;
import java.util.UUID;

/**
 * What a slot must hold: a salon, the occupied minutes, an optional master and, when a visit is being moved, the
 * appointment whose current time must not count.
 */
public record SlotQuery(UUID partnerId, ZoneId zone, int occupiedMinutes, UUID specialistId, UUID excludeAppointmentId,
                        List<UUID> serviceIds) {
    /** A booked visit being moved: its own services apply. */
    public SlotQuery(UUID partnerId, ZoneId zone, int occupiedMinutes, UUID specialistId, UUID excludeAppointmentId) {
        this(partnerId, zone, occupiedMinutes, specialistId, excludeAppointmentId, null);
    }
}
