package com.zangar.homeservices.marketing.application.providers;

import com.zangar.homeservices.marketing.domain.SpendRules.Blocker;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.AdDraft;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.SampleReport;
import java.util.List;
import java.util.UUID;

/** Results of the provider use cases. */
public final class ProviderModels {
    private ProviderModels() {}

    /** `kind` is ads or message; `status` is mock, connected or not_connected. */
    public record ProviderView(String key, String kind, String name, String status) {}

    /** Ad providers read `campaignId`, message providers read `recipient`. */
    public record DryRunInput(UUID campaignId, String recipient) {}

    /** `gateAllowed` and `blockers` are what a launch would meet now; a dry run never launches. */
    public record AdDryRun(boolean gateAllowed, List<Blocker> blockers, AdDraft draft, List<String> validationProblems,
                           String launchNote, SampleReport sample) {}

    public record MessageDryRun(boolean wouldSend, List<Blocker> blockers) {}

    /** Exactly one of `ad` and `message` is set. */
    public record DryRun(String provider, boolean dryRun, boolean mock, AdDryRun ad, MessageDryRun message) {}
}
