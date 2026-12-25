package com.zangar.homeservices.booking.domain;

import java.util.Set;
import java.util.UUID;

/**
 * The order state machine. Each action lists the statuses it may start from; everything else is invalid_state (409).
 * pending -> confirmed|declined (business) -> assigned (business) -> accepted (pro) -> en_route -> arrived -> in_progress -> completed (pro)
 * cancel: consumer before the master leaves, business until the work starts; the pro can hand a job back (-> confirmed).
 */
public final class BookingLifecycle {
    private BookingLifecycle() {}

    /** Statuses in which an order ends without the work being done. */
    public static final Set<String> CLOSED = Set.of("cancelled", "declined");
    public static final Set<String> STATUSES = Set.of("pending", "confirmed", "declined", "cancelled", "assigned", "accepted",
            "en_route", "arrived", "in_progress", "completed");

    public static final Set<String> CONSUMER_CANCEL = Set.of("pending", "confirmed", "assigned", "accepted");
    public static final Set<String> BUSINESS_CANCEL = Set.of("confirmed", "assigned", "accepted", "en_route", "arrived");
    public static final Set<String> RESCHEDULABLE = Set.of("pending", "confirmed", "assigned", "accepted");

    /** Specialist argument of a transition: {@code KEEP} leaves the assignment, {@code CLEAR} removes it, anything else assigns. */
    public static final UUID KEEP = new UUID(0, 0), CLEAR = new UUID(0, 1);

    /** Structured B5 category for a cancellation touch: explicit category wins, free text alone reads as "other". */
    public static String cancelCategory(String category, String reason) {
        if (category != null && !category.isBlank()) return category.strip();
        return reason == null || reason.isBlank() ? null : "other";
    }

    /**
     * A decline reason (B3, partner or specialist) as it rides on the audit event detail: "reason" or "reason: comment".
     * Length is bounded by the DTO (reason ≤14 + comment ≤240 < the 300-char detail check).
     */
    public static String declineDetail(String reason, String comment) {
        String r = reason == null ? null : reason.strip();
        String c = comment == null || comment.isBlank() ? null : comment.strip();
        if (r == null && c == null) return null;
        return (r == null ? "" : r) + (c == null ? "" : (r == null ? "" : ": ") + c);
    }
}
