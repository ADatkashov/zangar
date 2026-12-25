package com.zangar.beauty.appointment.domain;

import java.util.Set;

/** Every status change an actor may request: who, from which statuses and to which one. */
public enum AppointmentTransition {
    CONSUMER_CANCEL("cancel", "consumer", "cancelled", "pending", "confirmed", "assigned", "accepted"),
    /** Confirming with a specialist goes straight to assigned. */
    BUSINESS_CONFIRM("confirm", "business", "confirmed", "pending"),
    BUSINESS_DECLINE("decline", "business", "declined", "pending"),
    BUSINESS_ASSIGN("assign", "business", "assigned", "confirmed"),
    BUSINESS_CANCEL("cancel", "business", "cancelled", "confirmed", "assigned", "accepted"),
    BUSINESS_START("start", "business", "in_progress", "assigned", "accepted"),
    BUSINESS_COMPLETE("complete", "business", "completed", "in_progress"),
    BUSINESS_NO_SHOW("no_show", "business", "no_show", "confirmed", "assigned", "accepted"),
    PRO_ACCEPT("accept", "pro", "accepted", "assigned"),
    /** A specialist declining releases the appointment back to the salon. */
    PRO_DECLINE("decline", "pro", "confirmed", "assigned", "accepted"),
    PRO_START("start", "pro", "in_progress", "accepted"),
    PRO_COMPLETE("complete", "pro", "completed", "in_progress");

    private final String action;
    private final String actorRole;
    private final String to;
    private final Set<String> from;

    AppointmentTransition(String action, String actorRole, String to, String... from) {
        this.action = action;
        this.actorRole = actorRole;
        this.to = to;
        this.from = Set.of(from);
    }

    public String action() { return action; }
    public String actorRole() { return actorRole; }
    public String to() { return to; }
    public Set<String> from() { return from; }
    public boolean allows(String status) { return from.contains(status); }
    public boolean clearsSpecialist() { return this == PRO_DECLINE; }
}
