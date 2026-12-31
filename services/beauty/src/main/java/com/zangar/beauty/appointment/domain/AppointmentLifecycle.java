package com.zangar.beauty.appointment.domain;

import com.zangar.beauty.web.ApiException;
import java.time.Instant;
import java.util.Set;
import org.springframework.http.HttpStatus;

/**
 * Beauty appointment lifecycle. The server owns every transition; clients call fixed
 * action endpoints and never send a target status or price.
 */
public final class AppointmentLifecycle {
    private static final Set<String> STATUSES = Set.of(
            "pending", "confirmed", "declined", "assigned", "accepted", "in_progress", "completed", "cancelled", "no_show");
    private static final Set<String> RESCHEDULABLE = Set.of("pending", "confirmed", "assigned", "accepted");

    private AppointmentLifecycle() {}

    public static Set<String> statuses() { return STATUSES; }

    /** Optional status filter of the appointment lists. */
    public static String checkedStatus(String status) {
        if (status == null || status.isBlank()) return null;
        if (!STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid appointment status");
        }
        return status;
    }

    public static void requireReschedulable(String status) {
        if (!RESCHEDULABLE.contains(status)) throw invalidState();
    }

    /**
     * An accepted visit returns to assigned so the specialist accepts the new time. A confirmed visit that the move
     * gives a specialist becomes assigned, as on confirmation: specialists do not see confirmed visits.
     */
    public static String statusAfterReschedule(String status, boolean hasSpecialist) {
        if ("accepted".equals(status)) return "assigned";
        return "confirmed".equals(status) && hasSpecialist ? "assigned" : status;
    }

    public static void requireCompleted(String status) {
        if (!"completed".equals(status)) throw invalidState();
    }

    public static void requireNoShowAllowed(String status, Instant slotStart, Instant now) {
        if (!AppointmentTransition.BUSINESS_NO_SHOW.allows(status) || now.isBefore(slotStart)) {
            throw invalidState();
        }
    }

    /** A client that states the version it saw must not overwrite a later change. */
    public static void requireVersion(int current, Integer expected) {
        if (expected != null && expected != current) throw staleVersion();
    }

    public static ApiException staleVersion() {
        return new ApiException(HttpStatus.CONFLICT, "stale_version", "The appointment has changed; reload it and try again");
    }

    public static ApiException invalidState() {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", "Appointment cannot perform this action in its current status");
    }
}
