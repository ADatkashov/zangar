package com.zangar.homeservices.support.application.control;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Control support queue with SLA (074) and assignment (075). */
public final class ControlSupportDtos {
    private ControlSupportDtos() {}

    /** A null or blank assigneeSubject unassigns. Only the caller or an active Control operator may be assigned. */
    public record AssignmentInput(@Size(max = 128) String assigneeSubject) {}

    public record PriorityInput(@NotBlank @Pattern(regexp = "high|medium|low") String priority) {}

    public record QueueItem(UUID id, String category, String priority, String status, String message, String orderNumber,
                     String assigneeSubject, String assigneeName, OffsetDateTime createdAt, OffsetDateTime dueAt,
                     OffsetDateTime repliedAt, boolean overdue, Long minutesLeft) {}

    public record QueueCounts(long open, long answered, long overdue, long unassigned, long mine) {}

    public record QueuePage(long total, QueueCounts counts, List<QueueItem> items) {}

    public record NoteInput(@NotBlank @Size(max = 1000) String body) {}

    public record Note(UUID id, String authorName, String body, OffsetDateTime createdAt) {}

    public record NotePage(long total, List<Note> items) {}

    public record PriorityStat(String priority, int slaMinutes, long open, long overdue) {}

    public record Sla(int days, long total, long open, long answered, long overdue, long unassignedOpen, Long averageFirstResponseMinutes,
               Integer withinSlaPercent, List<PriorityStat> byPriority) {}
}
