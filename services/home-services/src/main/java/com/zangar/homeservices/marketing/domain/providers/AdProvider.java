package com.zangar.homeservices.marketing.domain.providers;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * An advertising network. The port deliberately has no operation that launches or spends: only drafts, checks, a simulated
 * launch and sample figures. A real launch needs a new port method that goes through the spend gate.
 */
public interface AdProvider {
    String key();

    String displayName();

    /** The campaign channel whose budget pays for this network; empty when campaigns cannot name the network yet. */
    Optional<String> campaignChannel();

    ProviderStatus status();

    AdDraft createDraft(DraftSource source);

    List<String> validate(AdDraft draft);

    /** Returns a note on what was simulated. */
    String dryRunLaunch(AdDraft draft);

    SampleReport sampleReport(AdDraft draft);

    /** The campaign fields a draft is built from. */
    record DraftSource(UUID campaignId, String name, List<String> cities, long budgetTotalTenge, String headline, String body,
                       String startsAt, String endsAt, boolean approved) {}

    /** `externalRef` is made up by the adapter and stored nowhere. */
    record AdDraft(String externalRef, DraftSource source) {}

    /** Invented figures for screens and contract tests. They are never stored and never counted as spend or analytics. */
    record SampleReport(boolean mock, String label, long impressions, long clicks, long conversions) {}
}
