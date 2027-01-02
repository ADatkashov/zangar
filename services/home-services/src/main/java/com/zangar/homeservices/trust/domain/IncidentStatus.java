package com.zangar.homeservices.trust.domain;

/** Lifecycle of a security incident: one step forward at a time; only a resolved incident can be reopened. */
public enum IncidentStatus {
    OPEN, TRIAGED, CONTAINED, RESOLVED, CLOSED;

    public boolean canBecome(IncidentStatus next) {
        return next.ordinal() == ordinal() + 1 || this == RESOLVED && next == OPEN;
    }
}
