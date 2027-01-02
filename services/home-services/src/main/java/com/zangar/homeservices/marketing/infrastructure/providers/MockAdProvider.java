package com.zangar.homeservices.marketing.infrastructure.providers;

import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import java.util.List;
import java.util.Optional;

/** An offline advertising network: no network client, no credentials, fixed sample figures. */
final class MockAdProvider implements AdProvider {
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
        return AdChecks.problems(draft);
    }

    @Override
    public String dryRunLaunch(AdDraft draft) {
        return "Simulated only: nothing was created at " + displayName + " and no money was spent";
    }

    @Override
    public SampleReport sampleReport(AdDraft draft) {
        return AdChecks.SAMPLE;
    }
}
