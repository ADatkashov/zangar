package com.zangar.beauty.appointment.domain;

import java.time.ZoneId;
import java.util.UUID;

/**
 * What a slot must hold: a salon, the occupied minutes, an optional master and, when a visit is being moved, the
 * appointment whose current time must not count.
 */
public record SlotQuery(UUID partnerId, ZoneId zone, int occupiedMinutes, UUID specialistId, UUID excludeAppointmentId) {}
