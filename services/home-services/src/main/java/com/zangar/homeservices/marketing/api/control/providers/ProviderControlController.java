package com.zangar.homeservices.marketing.api.control.providers;

import com.zangar.homeservices.marketing.application.providers.AdAccountService;
import com.zangar.homeservices.marketing.application.providers.MarketingProviderService;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.AdCost;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.IntegrationView;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.RemoteCampaign;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.DryRun;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.DryRunInput;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.ProviderView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Marketing providers for ZANGAR Control: what is wired, and simulations that send and spend nothing. */
@RestController
@RequestMapping("/api/v1/control/marketing")
class ProviderControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";

    private static final String MARKETING_SPEND_CONFIRM =
            "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_SPEND_CONFIRM')";

    record DryRunBody(UUID campaignId) {}

    record CampaignBody(@NotNull UUID campaignId) {}

    private final MarketingProviderService providers;

    private final AdAccountService ads;

    ProviderControlController(MarketingProviderService providers, AdAccountService ads) {
        this.ads = ads;
        this.providers = providers;
    }

    @GetMapping("/integrations")
    @PreAuthorize(MARKETING_READ)
    List<IntegrationView> integrations() {
        return providers.integrations();
    }

    @PostMapping("/providers/{key}/campaigns")
    @PreAuthorize(MARKETING_SPEND_CONFIRM)
    RemoteCampaign createPaused(@AuthenticationPrincipal Jwt actor, @PathVariable String key, @Valid @RequestBody CampaignBody body) {
        return ads.createPaused(actor, key, body.campaignId());
    }

    @GetMapping("/providers/{key}/cost")
    @PreAuthorize(MARKETING_READ)
    AdCost cost(@PathVariable String key,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        return ads.cost(key, from, to);
    }

    @GetMapping("/providers")
    @PreAuthorize(MARKETING_READ)
    List<ProviderView> list() {
        return providers.list();
    }

    @PostMapping("/providers/{key}/dry-run")
    @PreAuthorize(MARKETING_WRITE)
    DryRun dryRun(@AuthenticationPrincipal Jwt actor, @PathVariable String key, @Valid @RequestBody DryRunBody body) {
        return providers.dryRun(actor, key, new DryRunInput(body.campaignId()));
    }
}
