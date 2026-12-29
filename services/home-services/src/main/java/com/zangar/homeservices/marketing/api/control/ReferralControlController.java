package com.zangar.homeservices.marketing.api.control;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.ReferralModels.Program;
import com.zangar.homeservices.marketing.application.ReferralModels.ProgramInput;
import com.zangar.homeservices.marketing.application.ReferralModels.ReferralView;
import com.zangar.homeservices.marketing.application.ReferralService;
import com.zangar.homeservices.marketing.application.control.ReferralAdminService;

/** Control referral program configuration, review, revocation and reconciliation. */
@RestController
class ReferralControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    record ProgramBody(@Min(0) long referrerRewardTenge, @Min(0) long refereeRewardTenge, @Min(0) long minOrderTenge,
                       @Min(1) @Max(1000) int maxRewardedPerReferrer, @Min(1) @Max(365) int rewardValidDays) {}

    record QualifyBody(@NotNull UUID orderId) {}

    record RevokeBody(@NotBlank @Size(max = 300) String reason) {}

    private final ReferralService referrals;
    private final ReferralAdminService admin;

    ReferralControlController(ReferralService referrals, ReferralAdminService admin) {
        this.referrals = referrals;
        this.admin = admin;
    }

    @GetMapping("/api/v1/control/marketing/referral/program")
    @PreAuthorize(MARKETING_READ)
    Program program() {
        return referrals.program();
    }

    @PutMapping("/api/v1/control/marketing/referral/program")
    @PreAuthorize(MARKETING_WRITE)
    Program updateProgram(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ProgramBody b) {
        return admin.updateProgram(actor, new ProgramInput(b.referrerRewardTenge(),
                b.refereeRewardTenge(), b.minOrderTenge(), b.maxRewardedPerReferrer(), b.rewardValidDays()));
    }

    @GetMapping("/api/v1/control/marketing/referrals")
    @PreAuthorize(MARKETING_READ)
    List<ReferralView> list(@RequestParam(required = false) String status) {
        return referrals.list(status);
    }

    @PostMapping("/api/v1/control/marketing/referrals/qualify")
    @PreAuthorize(MARKETING_WRITE)
    Map<String, String> qualify(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody QualifyBody b) {
        return Map.of("result", admin.qualify(actor, b.orderId()));
    }

    @PostMapping("/api/v1/control/marketing/referrals/{id}/revoke")
    @PreAuthorize(MARKETING_WRITE)
    ReferralView revoke(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody RevokeBody b) {
        return admin.revoke(actor, id, b.reason());
    }
}
