package com.zangar.homeservices.marketing.ai.api.control;

import com.zangar.homeservices.marketing.ai.application.AiMarketingService;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Control-only AI Marketing endpoints. The assistant produces an editable DRAFT; it can never launch or spend. */
@RestController
@RequestMapping("/api/v1/control/marketing/ai")
class AiMarketingControlController {
    record SettingsBody(@Min(0) @Max(4) int autonomyLevel, boolean emergencyStop, boolean externalOpsEnabled, boolean autopilotEnabled,
                        @Min(0) long monthlyLimitMicroUsd, @Min(0) long maxDailySpendTenge, @Min(0) long maxTotalSpendTenge) {}

    record PlanBody(@NotBlank @Size(max = 2000) String brief) {}

    private final AiMarketingService ai;
    private final JdbcClient jdbc;

    AiMarketingControlController(AiMarketingService ai, JdbcClient jdbc) {
        this.ai = ai;
        this.jdbc = jdbc;
    }

    @GetMapping("/settings")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AiMarketingService.Settings settings() {
        return ai.settings();
    }

    @PutMapping("/settings")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    AiMarketingService.Settings update(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody SettingsBody b) {
        AiMarketingService.Settings s = ai.updateSettings(actor.getSubject(), new AiMarketingService.SettingsInput(b.autonomyLevel(),
                b.emergencyStop(), b.externalOpsEnabled(), b.autopilotEnabled(), b.monthlyLimitMicroUsd(), b.maxDailySpendTenge(),
                b.maxTotalSpendTenge()));
        ControlAudit.record(jdbc, actor, "marketing.ai.settings", "level=" + b.autonomyLevel() + ",stop=" + b.emergencyStop());
        return s;
    }

    @GetMapping("/usage")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AiMarketingService.Usage usage() {
        return ai.usage();
    }

    @PostMapping("/plan")
    @PreAuthorize("hasAuthority('ROLE_control')")
    AiMarketingService.PlanResult plan(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody PlanBody b) {
        AiMarketingService.PlanResult r = ai.plan(actor.getSubject(), b.brief());
        ControlAudit.record(jdbc, actor, "marketing.ai.plan", r.campaign().id().toString());
        return r;
    }
}
