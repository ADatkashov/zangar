package com.zangar.homeservices.marketing.application.providers;

import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.SpendGate;
import com.zangar.homeservices.marketing.domain.PaidChannels;
import com.zangar.homeservices.marketing.domain.PushCreative;
import com.zangar.homeservices.marketing.domain.SpendRules.Blocker;
import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.AdDraft;
import com.zangar.homeservices.marketing.domain.providers.AdProvider.DraftSource;
import com.zangar.homeservices.web.ApiException;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;

/**
 * Simulates a launch on an ad network. The verdict comes from the {@link SpendGate} (budgets, owner confirmation, emergency
 * stop) that guards real campaign launches. Read only: no spend, analytics or campaign row is written.
 */
@Service
public class AdDryRunService {
    private static final String DEFAULT_LOCALE = "ru";

    private final CampaignService campaigns;
    private final SpendGate gate;

    AdDryRunService(CampaignService campaigns, SpendGate gate) {
        this.campaigns = campaigns;
        this.gate = gate;
    }

    ProviderModels.AdDryRun dryRun(AdProvider provider, UUID campaignId) {
        CampaignView campaign = campaigns.get(campaignId);
        requireMatchingChannel(provider, campaign.channel());
        AdDraft draft = provider.createDraft(source(campaign));
        List<Blocker> blockers = new ArrayList<>(gate.status(campaign).blockers());
        if (provider.campaignChannel().isEmpty()) {
            blockers.add(new Blocker("channel_not_supported", "Campaigns have no channel for this network, so it has no budget"));
        }
        return new ProviderModels.AdDryRun(blockers.isEmpty(), blockers, draft, provider.validate(draft),
                provider.dryRunLaunch(draft), provider.sampleReport(draft));
    }

    private static void requireMatchingChannel(AdProvider provider, String channel) {
        boolean matches = provider.campaignChannel().map(channel::equals).orElse(true);
        if (!PaidChannels.isPaid(channel) || !matches) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "channel_mismatch", "The campaign channel does not fit this provider");
        }
    }

    private static DraftSource source(CampaignView c) {
        return new DraftSource(c.id(), c.name(), c.cities(), c.budgetTotalTenge(),
                PushCreative.text(c.creative(), "title", DEFAULT_LOCALE).orElse(null),
                PushCreative.text(c.creative(), "body", DEFAULT_LOCALE).orElse(null),
                c.startsAt(), c.endsAt(), "approved".equals(c.approvalStatus()));
    }
}
