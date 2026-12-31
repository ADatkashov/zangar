package com.zangar.homeservices.marketing.domain.providers;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * An advertising network. No operation starts spending: a live adapter can only create a campaign that is paused (a person
 * activates it in the network's own console) and read what was spent. Callers pass the spend gate before creating one.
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

    /** Creates the campaign at the network in a paused state and returns the network's identifier. */
    default String createPaused(AdDraft draft) throws AdCallFailed {
        throw new AdCallFailed("not_supported", false);
    }

    /** Spend and delivery between two days, as the network reports them, in the ad account's currency. */
    default CostReport costReport(LocalDate from, LocalDate to) throws AdCallFailed {
        throw new AdCallFailed("not_supported", false);
    }

    record CostReport(String spend, long impressions, long clicks) {}

    /** {@code outcomeUnknown} is true when the network may have acted although no usable answer arrived. */
    final class AdCallFailed extends Exception {
        private final boolean outcomeUnknown;

        public AdCallFailed(String code, boolean outcomeUnknown) {
            super(code);
            this.outcomeUnknown = outcomeUnknown;
        }

        public boolean outcomeUnknown() {
            return outcomeUnknown;
        }
    }

    /** The campaign fields a draft is built from. */
    record DraftSource(UUID campaignId, String name, List<String> cities, long budgetTotalTenge, String headline, String body,
                       String startsAt, String endsAt, boolean approved) {}

    /** `externalRef` is made up by the adapter and stored nowhere. */
    record AdDraft(String externalRef, DraftSource source) {}

    /** Invented figures for screens and contract tests. They are never stored and never counted as spend or analytics. */
    record SampleReport(boolean mock, String label, long impressions, long clicks, long conversions) {}
}
