package com.zangar.homeservices.marketing.api.control.providers;

import com.zangar.homeservices.marketing.application.providers.MarketingProviderService;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.DryRun;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.DryRunInput;
import com.zangar.homeservices.marketing.application.providers.ProviderModels.ProviderView;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Marketing providers for ZANGAR Control: what is wired, and simulations that send and spend nothing. */
@RestController
@RequestMapping("/api/v1/control/marketing/providers")
class ProviderControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";

    record DryRunBody(UUID campaignId, @Size(max = 128) String recipient) {}

    private final MarketingProviderService providers;

    ProviderControlController(MarketingProviderService providers) {
        this.providers = providers;
    }

    @GetMapping
    @PreAuthorize(MARKETING_READ)
    List<ProviderView> list() {
        return providers.list();
    }

    @PostMapping("/{key}/dry-run")
    @PreAuthorize(MARKETING_WRITE)
    DryRun dryRun(@AuthenticationPrincipal Jwt actor, @PathVariable String key, @Valid @RequestBody DryRunBody body) {
        return providers.dryRun(actor, key, new DryRunInput(body.campaignId(), body.recipient()));
    }
}
