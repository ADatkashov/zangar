package com.zangar.homeservices.marketing.application.providers;

import com.zangar.homeservices.marketing.domain.SpendRules.Blocker;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.AdDraft;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.SampleReport;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

/** Results of the provider use cases. */
public final class ProviderModels {
    private ProviderModels() {}

    /** `kind` is ads or message; `status` is mock, connected or not_connected. */
    public record ProviderView(String key, String kind, String name, String status) {}

    /** Whether an integration is configured; {@code missingSettings} are environment variable names. */
    public record IntegrationView(String key, String kind, String configuration, boolean enabled, List<String> missingSettings) {}

    /** The campaign as the network knows it. It is always created paused. */
    public record RemoteCampaign(String provider, UUID campaignId, String externalRef, boolean paused) {}

    /** {@code spend} is a decimal in the ad account's currency; it is not written to the spend journal. */
    public record AdCost(String provider, LocalDate from, LocalDate to, String spend, long impressions, long clicks) {}

    /** Ad providers read `campaignId`, message providers read `recipient`. */
    public record DryRunInput(UUID campaignId) {}

    /** `gateAllowed` and `blockers` are what a launch would meet now; a dry run never launches. */
    public record AdDryRun(boolean gateAllowed, List<Blocker> blockers, AdDraft draft, List<String> validationProblems,
                           String launchNote, SampleReport sample) {}

    public record MessageDryRun(boolean wouldSend, List<Blocker> blockers) {}

    /** Exactly one of `ad` and `message` is set. */
    public record DryRun(String provider, boolean dryRun, boolean mock, AdDryRun ad, MessageDryRun message) {}
}
