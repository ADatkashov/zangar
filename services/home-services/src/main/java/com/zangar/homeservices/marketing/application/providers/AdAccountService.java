package com.zangar.homeservices.marketing.application.providers;

import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.SpendGate;
import com.zangar.homeservices.marketing.application.control.MarketingAuditService;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.AdCost;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.RemoteCampaign;
import com.zangar.homeservices.marketing.domain.providers.AdProvider;
import com.zangar.homeservices.marketing.domain.providers.ProviderStatus;
import com.zangar.homeservices.marketing.infrastructure.ProviderCampaignRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;

/**
 * The live operations of ad networks: creating a paused campaign, behind the same spend gate as a launch, and reading costs.
 * Deliberately not transactional: no database transaction is open while the network is called.
 */
@Service
public class AdAccountService {
    private static final String EXTERNAL_FLAG = "marketing.external_providers";
    private static final int MAX_REPORT_DAYS = 93;

    private final List<AdProvider> providers;
    private final CampaignService campaigns;
    private final SpendGate gate;
    private final MarketingFlags flags;
    private final ProviderCampaignRepository links;
    private final MarketingAuditService audit;

    AdAccountService(List<AdProvider> providers, CampaignService campaigns, SpendGate gate, MarketingFlags flags,
                     ProviderCampaignRepository links, MarketingAuditService audit) {
        this.providers = providers;
        this.campaigns = campaigns;
        this.gate = gate;
        this.flags = flags;
        this.links = links;
        this.audit = audit;
    }

    /** Repeating the call returns the campaign already created; an unknown outcome is never retried automatically. */
    public RemoteCampaign createPaused(Jwt actor, String key, UUID campaignId) {
        AdProvider provider = live(key);
        CampaignView campaign = campaigns.get(campaignId);
        if (!provider.campaignChannel().map(campaign.channel()::equals).orElse(false)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "channel_mismatch", "The campaign channel does not fit this provider");
        }
        var existing = links.find(key, campaignId);
        if (existing.isPresent() && "created".equals(existing.get().status())) {
            return new RemoteCampaign(key, campaignId, existing.get().externalRef(), true);
        }
        var blockers = gate.status(campaign).blockers();
        if (!blockers.isEmpty()) {
            throw new ApiException(HttpStatus.CONFLICT, blockers.getFirst().code(), blockers.getFirst().message());
        }
        var draft = provider.createDraft(AdDryRunService.source(campaign));
        var problems = provider.validate(draft);
        if (!problems.isEmpty()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, problems.getFirst(), "The campaign is not ready for the network");
        }
        if (!links.claim(key, campaignId, actor.getSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "creation_unresolved",
                    "An earlier attempt has no known result; check the ad account before anything else");
        }
        audit.record(actor, "marketing.provider.campaign_create", key + ":" + campaignId);
        try {
            String ref = provider.createPaused(draft);
            links.finish(key, campaignId, "created", ref);
            return new RemoteCampaign(key, campaignId, ref, true);
        } catch (AdProvider.AdCallFailed e) {
            links.finish(key, campaignId, e.outcomeUnknown() ? "unknown" : "failed", null);
            throw failed(e);
        }
    }

    /** A missing end is today (UTC) and a missing start is 30 days before the end. */
    public AdCost cost(String key, LocalDate start, LocalDate end) {
        LocalDate to = end != null ? end : LocalDate.now(ZoneOffset.UTC);
        LocalDate from = start != null ? start : to.minusDays(29);
        if (to.isBefore(from) || from.plusDays(MAX_REPORT_DAYS).isBefore(to)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Period must be 1.." + MAX_REPORT_DAYS + " days");
        }
        try {
            var report = live(key).costReport(from, to);
            return new AdCost(key, from, to, report.spend(), report.impressions(), report.clicks());
        } catch (AdProvider.AdCallFailed e) {
            throw failed(e);
        }
    }

    private AdProvider live(String key) {
        AdProvider provider = providers.stream().filter(p -> p.key().equals(key)).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "provider_not_found", "Unknown provider"));
        if (provider.status() != ProviderStatus.CONNECTED) {
            throw new ApiException(HttpStatus.CONFLICT, "provider_not_configured", "This ad network is not configured");
        }
        flags.require(EXTERNAL_FLAG);
        return provider;
    }

    private static ApiException failed(AdProvider.AdCallFailed e) {
        return new ApiException(HttpStatus.BAD_GATEWAY, e.getMessage(), "The ad network call did not succeed");
    }
}
