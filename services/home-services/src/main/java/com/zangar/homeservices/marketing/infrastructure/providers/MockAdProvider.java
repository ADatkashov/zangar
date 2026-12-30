package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

/** An offline advertising network: no network client, no credentials, fixed sample figures. */
final class MockAdProvider implements AdProvider {
    private static final SampleReport SAMPLE = new SampleReport(true, "MOCK SAMPLE - invented figures, not campaign data", 1000, 40, 3);

    private final String key;
    private final String displayName;
    private final String campaignChannel;

    MockAdProvider(String key, String displayName, String campaignChannel) {
        this.key = key;
        this.displayName = displayName;
        this.campaignChannel = campaignChannel;
    }

    @Override
    public String key() {
        return key;
    }

    @Override
    public String displayName() {
        return displayName;
    }

    @Override
    public Optional<String> campaignChannel() {
        return Optional.ofNullable(campaignChannel);
    }

    @Override
    public ProviderStatus status() {
        return ProviderStatus.MOCK;
    }

    @Override
    public AdDraft createDraft(DraftSource source) {
        return new AdDraft("mock-" + key + "-" + source.campaignId(), source);
    }

    @Override
    public List<String> validate(AdDraft draft) {
        DraftSource s = draft.source();
        List<String> problems = new ArrayList<>();
        if (!s.approved()) problems.add("campaign_not_approved");
        if (s.cities().isEmpty()) problems.add("city_missing");
        if (s.startsAt() == null || s.endsAt() == null) problems.add("period_missing");
        if (s.budgetTotalTenge() <= 0) problems.add("budget_zero");
        if (s.headline() == null) problems.add("headline_missing");
        if (s.body() == null) problems.add("body_missing");
        return problems;
    }

    @Override
    public String dryRunLaunch(AdDraft draft) {
        return "Simulated only: nothing was created at " + displayName + " and no money was spent";
    }

    @Override
    public SampleReport sampleReport(AdDraft draft) {
        return SAMPLE;
    }
}
