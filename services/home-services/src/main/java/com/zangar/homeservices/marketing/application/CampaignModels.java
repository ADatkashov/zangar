package com.zangar.homeservices.marketing.application;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import tools.jackson.databind.JsonNode;

/** Inputs and results of the campaign use cases. */
public final class CampaignModels {
    private CampaignModels() {}

    public record CampaignView(UUID id, String name, String objective, String channel, String status, String approvalStatus,
                               List<String> services, List<String> cities, JsonNode audience, JsonNode creative,
                               String landingDeepLink, String startsAt, String endsAt, long budgetTotalTenge,
                               long budgetDailyTenge, String fundingSource, UUID partnerId, String failureReason,
                               String createdBy, String createdAt, String updatedAt) {}

    public record CampaignInput(String name, String objective, String channel, List<String> services, List<String> cities,
                                JsonNode audience, JsonNode creative, String landingDeepLink, OffsetDateTime startsAt,
                                OffsetDateTime endsAt, Long budgetTotalTenge, Long budgetDailyTenge, String fundingSource,
                                UUID partnerId) {}

    public record HistoryEntry(String action, String fromStatus, String toStatus, String note, String actor, String at) {}
}
