package com.zangar.homeservices.marketing.api.control;

import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.MarketingPushService;
import com.zangar.homeservices.marketing.application.PushModels.DispatchResult;
import com.zangar.homeservices.marketing.application.PushModels.Report;
import com.zangar.homeservices.marketing.application.control.CampaignAdminService;

/** Control triggers and reads marketing push sends. Idempotent: repeating a dispatch only reaches people not handled yet. */
@RestController
class PushCampaignController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private final CampaignAdminService campaigns;
    private final MarketingPushService push;

    PushCampaignController(CampaignAdminService campaigns, MarketingPushService push) {
        this.campaigns = campaigns;
        this.push = push;
    }

    @PostMapping("/api/v1/control/marketing/campaigns/{id}/push/dispatch")
    @PreAuthorize(MARKETING_WRITE)
    DispatchResult dispatch(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                            @RequestParam(defaultValue = "200") int batch) {
        return campaigns.dispatchPush(actor, id, batch);
    }

    @GetMapping("/api/v1/control/marketing/campaigns/{id}/push/report")
    @PreAuthorize(MARKETING_READ)
    Report report(@PathVariable UUID id) {
        return push.report(id);
    }
}
