package com.zangar.homeservices.settings.application;

import java.time.OffsetDateTime;
import java.util.List;

/** The maintenance switch as stored and as Control sees it. */
public final class MaintenanceModels {
    private MaintenanceModels() {}

    public record Row(boolean enabled, String message, OffsetDateTime from, OffsetDateTime to, String reason, OffsetDateTime updatedAt, String updatedBy) {}

    public record Window(String startsAt, String endsAt, String reason) {}

    public record JournalEntry(String at, String action, String actor) {}

    public record State(boolean enabled, boolean windowActive, boolean inForce, String message, Window window, String updatedAt, String updatedBy,
                        List<JournalEntry> journal) {}
}
