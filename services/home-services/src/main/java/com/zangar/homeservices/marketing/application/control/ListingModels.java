package com.zangar.homeservices.marketing.application.control;

import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Paged rows of the Control marketing screens. */
public final class ListingModels {
    private ListingModels() {}

    public record Page<T>(List<T> items, long total, Map<String, Long> counts, int offset, int limit) {}

    public record PromoRow(UUID id, String code, String kind, long value, String audienceRule, String serviceCode, long minOrderTenge,
                           Integer totalLimit, int perUserLimit, long used, Long budgetTenge, long spentTenge, String startsAt,
                           String endsAt, String status) {}

    public record CampaignRow(UUID id, String name, String objective, String channel, String status, String approvalStatus,
                              String startsAt, String endsAt, long budgetTotalTenge, long spentTenge, long views, long orders) {}

    public record CampaignTotals(long budgetTotalTenge, long spentTenge) {}

    public record CampaignPage(Page<CampaignRow> page, CampaignTotals totals) {}

    public record MailingRow(UUID id, String name, String channel, String status, String approvalStatus, String startsAt,
                             String audience, long sent, long failed, long noDevice, long opened, boolean deliverable) {}

    public record MailingTotals(long sent, long failed, long opened, Long openRateBps) {}

    public record MailingPage(Page<MailingRow> page, MailingTotals totals, List<String> unavailable) {}
}
