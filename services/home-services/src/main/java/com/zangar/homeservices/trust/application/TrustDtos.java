package com.zangar.homeservices.trust.application;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;

/** Wire shapes of the Control security API. */
public final class TrustDtos {
    private TrustDtos() {}

    public record EventView(long id, String type, String occurredAt, String actorSubject, String actorRole, String action,
                            String resourceType, String resourceId, UUID cityId, String city, String correlationId,
                            String result, String reasonCode, String severity) {}

    public record Count(String key, long count) {}

    public record CityCount(UUID cityId, String city, long count) {}

    public record DayCount(String date, long count) {}

    public record Summary(String from, String to, long totalEvents, List<Count> byType, List<Count> bySeverity,
                          List<CityCount> byCity, List<DayCount> series, List<Count> openIncidentsBySeverity,
                          long openFraudCases) {}

    public record IncidentView(UUID id, String title, String category, String severity, String status, String assignee,
                               UUID cityId, int version, String createdBy, String createdAt, String updatedAt) {}

    public record TimelineEntry(long id, String kind, String from, String to, String reason, String actor, String createdAt) {}

    public record IncidentDetail(IncidentView incident, List<TimelineEntry> timeline) {}

    public record CreateIncident(@NotBlank @Size(max = 200) String title, @NotNull String category, @NotNull String severity,
                                 UUID cityId, @NotBlank @Size(max = 500) String reason) {}

    public record AssignIncident(@Size(max = 128) String assignee, @NotBlank @Size(max = 500) String reason, @NotNull Integer version) {}

    public record ChangeSeverity(@NotNull String severity, @NotBlank @Size(max = 500) String reason, @NotNull Integer version) {}

    public record ChangeStatus(@NotNull String status, @NotBlank @Size(max = 500) String reason, @NotNull Integer version) {}

    public record RuleView(String key, int version, String mode, int threshold, int windowMinutes, String reason,
                           String changedBy, String createdAt, boolean enforceable) {}

    public record ChangeRule(@NotNull String mode, @NotNull Integer threshold, @NotNull Integer windowMinutes,
                             @NotBlank @Size(max = 500) String reason, @NotNull Integer version) {}

    public record SignalView(long id, String ruleKey, int ruleVersion, int observed, int threshold, int windowMinutes,
                             String explanation, List<String> facts, String createdAt) {}

    public record CaseView(UUID id, String ruleKey, String subjectId, String status, String createdAt, String updatedAt) {}

    public record CaseEvent(long id, String status, String reason, String actor, String createdAt) {}

    public record CaseDetail(CaseView fraudCase, List<SignalView> signals, List<CaseEvent> history) {}

    public record DecideCase(@NotNull String decision, @NotBlank @Size(max = 500) String reason) {}
}
