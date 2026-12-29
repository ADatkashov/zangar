package com.zangar.homeservices.marketing.application;

import java.util.List;
import java.util.UUID;
import tools.jackson.databind.JsonNode;

/** Inputs and results of the marketing automation use cases. */
public final class AutomationModels {
    private AutomationModels() {}

    /** {@code push} needs a campaignId; {@code task} needs a taskTitle. */
    public record Action(String type, UUID campaignId, String taskTitle) {}

    /** {@code inactiveDays} only for inactive_customer; {@code maxAgeDays} ignores occurrences older than that when they are first seen. */
    public record Definition(String trigger, Integer inactiveDays, Integer maxAgeDays, JsonNode conditions, Integer delayMinutes, Action action) {}

    public record VersionView(int version, String state, Definition definition, String createdBy, String createdAt, String publishedBy, String publishedAt) {}

    public record AutomationView(UUID id, String name, boolean enabled, Integer publishedVersion, Integer draftVersion, String updatedAt) {}

    public record AutomationDetail(AutomationView automation, List<VersionView> versions) {}

    public record AutomationList(boolean emergencyStop, List<AutomationView> items) {}

    public record TriggerView(String trigger, String subjectType, String description, boolean available, String unavailableReason, String actionType) {}

    /** Counts only. Consumer counts below the minimum cohort are null and belowMinimum is true. */
    public record Preview(Long matched, Long alreadyEnrolled, Long pushConsented, boolean belowMinimum, int minimumCohort, String actionType) {}

    public record RunResult(int enrolled, int sent, int tasksCreated, int skipped, int deferred, int failed, int dead) {}

    public record RunView(UUID id, int version, String actor, RunResult result, String at) {}

    /** No subject identifiers. */
    public record DeadLetter(UUID jobId, UUID automationId, int version, String subjectType, int attempts, String reason, String updatedAt) {}

    /** {@code subjectId} is a partner or specialist id (never a consumer). */
    public record FollowupTask(UUID id, UUID automationId, String subjectType, String subjectId, String title, String status, String createdAt,
                               String closedAt) {}
}
