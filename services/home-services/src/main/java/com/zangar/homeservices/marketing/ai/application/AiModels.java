package com.zangar.homeservices.marketing.ai.application;

import java.util.List;
import java.util.UUID;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;

/** Inputs and results of the AI marketing use cases. */
public final class AiModels {
    private AiModels() {}

    public record Settings(int autonomyLevel, boolean emergencyStop, boolean externalOpsEnabled, boolean autopilotEnabled,
                           long monthlyLimitMicroUsd, long maxDailySpendTenge, long maxTotalSpendTenge, String updatedBy, String updatedAt) {}

    public record SettingsInput(int autonomyLevel, boolean emergencyStop, boolean externalOpsEnabled, boolean autopilotEnabled,
                                long monthlyLimitMicroUsd, long maxDailySpendTenge, long maxTotalSpendTenge) {}

    public record Usage(long monthMicroUsd, long monthLimitMicroUsd, long requestsThisMonth, long mockRequestsThisMonth) {}

    public record PlanResult(UUID runId, boolean mock, boolean injectionSuspected, String rationale, List<String> assumptions,
                             List<String> risks, CampaignView campaign) {}

    /** {@code draft} is always true: a task's output is text for a human and is never applied by the service. */
    public record AgentTask(UUID id, String agent, String action, String status, String output, boolean mock, boolean draft,
                            boolean requiresHumanApproval, boolean injectionSuspected, String failureCode, String requestedBy,
                            String createdAt, String reviewStatus, String reviewedBy, String reviewedAt, String reviewNote,
                            UUID contentItemId) {}

    public record TaskFilter(String agent, String status, String reviewStatus) {}

    public record Approval(UUID id, String actionType, String kind, String status, UUID campaignId, long spendTenge, String rationale,
                           String requestedBy, String decidedBy, String decisionNote, String failureCode, String expiresAt, String createdAt) {}
}
