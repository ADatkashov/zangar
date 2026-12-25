package com.zangar.homeservices.marketing.ai.api.control;

import com.zangar.homeservices.marketing.ai.application.AiModels.PlanResult;
import com.zangar.homeservices.marketing.ai.application.AiModels.Settings;
import com.zangar.homeservices.marketing.ai.application.AiModels.SettingsInput;
import com.zangar.homeservices.marketing.ai.application.AiModels.Usage;
import com.zangar.homeservices.marketing.ai.application.AiSettingsService;
import com.zangar.homeservices.marketing.ai.application.control.AiAssistantAdminService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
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

    private final AiSettingsService ai;
    private final AiAssistantAdminService admin;

    AiMarketingControlController(AiSettingsService ai, AiAssistantAdminService admin) {
        this.ai = ai;
        this.admin = admin;
    }

    @GetMapping("/settings")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Settings settings() {
        return ai.settings();
    }

    @PutMapping("/settings")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Settings update(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody SettingsBody b) {
        return admin.updateSettings(actor, new SettingsInput(b.autonomyLevel(),
                b.emergencyStop(), b.externalOpsEnabled(), b.autopilotEnabled(), b.monthlyLimitMicroUsd(), b.maxDailySpendTenge(),
                b.maxTotalSpendTenge()));
    }

    @GetMapping("/usage")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Usage usage() {
        return ai.usage();
    }

    @PostMapping("/plan")
    @PreAuthorize("hasAuthority('ROLE_control')")
    PlanResult plan(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody PlanBody b) {
        return admin.plan(actor, b.brief());
    }
}
