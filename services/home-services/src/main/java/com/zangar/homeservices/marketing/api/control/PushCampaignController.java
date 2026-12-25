package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.MarketingPushService;
import com.zangar.homeservices.web.ControlAudit;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Control triggers and reads marketing push sends. Idempotent: repeating a dispatch only reaches people not handled yet. */
@RestController
class PushCampaignController {
    private final MarketingPushService push;
    private final JdbcClient jdbc;

    PushCampaignController(MarketingPushService push, JdbcClient jdbc) {
        this.push = push;
        this.jdbc = jdbc;
    }

    @PostMapping("/api/v1/control/marketing/campaigns/{id}/push/dispatch")
    @PreAuthorize("hasAuthority('ROLE_control')")
    MarketingPushService.DispatchResult dispatch(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                                                 @RequestParam(defaultValue = "200") int batch) {
        MarketingPushService.DispatchResult r = push.dispatch(id, batch);
        ControlAudit.record(jdbc, actor, "marketing.push.dispatch", id + ":" + r.sent());
        return r;
    }

    @GetMapping("/api/v1/control/marketing/campaigns/{id}/push/report")
    @PreAuthorize("hasAuthority('ROLE_control')")
    MarketingPushService.Report report(@PathVariable UUID id) {
        return push.report(id);
    }
}
