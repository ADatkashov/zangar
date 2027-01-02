package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.SpendRules.Blocker;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Inputs and results of the budget, spend and emergency stop use cases. All money is integer tenge (KZT). */
public final class BudgetModels {
    private BudgetModels() {}

    public record BudgetInput(String scope, String key, String month, long amountTenge, String note) {}

    public record BudgetLine(String scope, String key, long limitTenge, long actualTenge, long remainingTenge, Long usedPercent,
                             String alert, Long forecastTenge) {}

    public record BudgetReport(String month, String currency, boolean emergencyStop, boolean adsPaidEnabled, List<BudgetLine> lines,
                               List<BudgetLine> alerts, List<Integer> alertThresholdsPercent, String forecastMethod,
                               String forecastUnavailableReason) {}

    public record SpendInput(LocalDate spentOn, long amountTenge, String channel, UUID campaignId, String city, String service,
                             String sourceNote, String idempotencyKey, Long correctsId) {}

    public record SpendEntry(long id, String spentOn, long amountTenge, String channel, UUID campaignId, String city,
                             String service, String source, String sourceNote, Long correctsId, String createdBy, String createdAt) {}

    public record JournalEntry(long id, String action, String scope, String key, String month, UUID campaignId,
                               Long oldAmountTenge, Long newAmountTenge, String note, String actor, String at) {}

    public record Confirmation(UUID id, UUID campaignId, long amountTenge, String note, String confirmedBy, String confirmedAt) {}

    /** Whether the campaign may be launched or resumed now, and every reason why not. */
    public record GateStatus(UUID campaignId, boolean paid, boolean allowed, List<Blocker> blockers, Confirmation confirmation) {}

    public record StopState(boolean engaged, String reason, String changedBy, String changedAt, List<UUID> pausedCampaigns) {}
}
