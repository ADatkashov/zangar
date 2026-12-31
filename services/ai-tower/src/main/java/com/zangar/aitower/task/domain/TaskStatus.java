package com.zangar.aitower.task.domain;

import java.util.EnumSet;
import java.util.Map;
import java.util.Set;

public enum TaskStatus {
    BACKLOG, TRIAGE, PLANNED, READY, ASSIGNED, IN_PROGRESS, BLOCKED, WAITING_FOR_DECISION, IN_REVIEW, TESTING,
    ACCEPTED, REJECTED, DONE, CANCELLED;

    public boolean satisfiesDependency() {
        return this == ACCEPTED || this == DONE;
    }

    public boolean terminal() {
        return this == DONE || this == CANCELLED;
    }

    /** Moves the owner may make by hand. IN_PROGRESS, IN_REVIEW and ACCEPTED come only from runs and reviews. */
    private static final Map<TaskStatus, Set<TaskStatus>> MANUAL = Map.of(
            BACKLOG, EnumSet.of(TRIAGE, PLANNED, READY, CANCELLED),
            TRIAGE, EnumSet.of(BACKLOG, PLANNED, READY, CANCELLED),
            PLANNED, EnumSet.of(BACKLOG, READY, CANCELLED),
            READY, EnumSet.of(PLANNED, BLOCKED, CANCELLED),
            ASSIGNED, EnumSet.of(READY, BLOCKED, CANCELLED),
            BLOCKED, EnumSet.of(READY, PLANNED, CANCELLED),
            WAITING_FOR_DECISION, EnumSet.of(READY, BLOCKED, CANCELLED),
            IN_REVIEW, EnumSet.of(TESTING, CANCELLED),
            TESTING, EnumSet.of(IN_REVIEW, CANCELLED),
            ACCEPTED, EnumSet.of(DONE, CANCELLED));

    public boolean canMoveTo(TaskStatus next) {
        return MANUAL.getOrDefault(this, Set.of()).contains(next);
    }
}
