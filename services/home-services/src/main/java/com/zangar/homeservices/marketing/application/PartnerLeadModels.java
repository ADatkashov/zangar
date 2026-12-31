package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.PartnerFunnel.Stage;
import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Partner acquisition CRM. Contact fields are personal data: PARTNER_LEADS only, never logged or audited. */
public final class PartnerLeadModels {
    private PartnerLeadModels() {}

    /** What an operator enters. consentNote says how the contact was obtained. */
    public record LeadInput(String type, String direction, String city, String source, String managerSubject,
            String organisationName, String contactName, String contactPhone, String contactEmail, String consentNote,
            String nextAction, LocalDate nextActionDue, LocalDate retentionUntil) {}

    public record LeadFilter(Stage stage, String direction, String city, String source, String managerSubject,
            LocalDate dueBy, boolean retentionDue) {}

    /** List row: no phone or e-mail. */
    public record LeadSummary(UUID id, String type, String direction, String city, String source, String managerSubject,
            Stage stage, String organisationName, String contactName, String nextAction, LocalDate nextActionDue,
            LocalDate retentionUntil, boolean erased, OffsetDateTime createdAt) {}

    public record Lead(UUID id, String type, String direction, String city, String source, String managerSubject, Stage stage,
            String lostReason, String organisationName, String contactName, String contactPhone, String contactEmail,
            String consentNote, String nextAction, LocalDate nextActionDue, LocalDate retentionUntil, UUID applicationId,
            UUID partnerId, OffsetDateTime createdAt, OffsetDateTime updatedAt, OffsetDateTime erasedAt) {}

    public record StageEvent(Stage fromStage, Stage toStage, String lostReason, String actor, OffsetDateTime occurredAt) {}

    public record ContactEvent(String channel, String outcome, String actor, OffsetDateTime occurredAt) {}

    /** What this service's own records say about the linked application and partner. */
    public record LinkedActivity(String applicationStatus, UUID partnerId, OffsetDateTime firstServiceAt,
            OffsetDateTime firstCompletedOrderAt) {}

    /** Advice only: the manual stage is never changed by it. */
    public record Suggestion(Stage stage, boolean differsFromManual, String unavailableReason, LinkedActivity activity) {}

    public record LeadDetail(Lead lead, List<StageEvent> stageHistory, List<ContactEvent> contactHistory, Suggestion suggestion) {}

    /** reached: leads that got at least this far; a lost lead counts up to the stage it was lost from. */
    public record StageStat(Stage stage, long current, long reached, Double conversionFromPrevious) {}

    public record Breakdown(String key, long total, long lost, Map<Stage, Long> reached) {}

    public record FunnelReport(long total, List<StageStat> stages, long lost, Map<String, Long> lostByReason,
            List<Breakdown> bySource, List<Breakdown> byCity) {}

    /**
     * The retention rules as configured. {@code preliminary} stays true until the legal review is done. {@code dueNow} is what
     * the next sweep would take; the totals and {@code lastRemovalAt} come from the Control audit trail.
     */
    public record RetentionView(boolean preliminary, boolean unprocessedEnabled, int unprocessedDays, String unprocessedAction,
            long dueNow, LocalDate nextDueOn, boolean datedEnabled, long anonymisedTotal, long deletedTotal,
            OffsetDateTime lastRemovalAt) {}

    public record FunnelRow(String source, String city, Stage stage, Stage lostFromStage, String lostReason, long count) {}
}
