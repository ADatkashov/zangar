package com.zangar.homeservices.marketing.api;

import com.zangar.homeservices.marketing.application.MarketingEventService;
import com.zangar.homeservices.marketing.application.PromoService;
import com.zangar.homeservices.marketing.application.ReferralService;
import com.zangar.homeservices.marketing.domain.PromoRejection;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

/** Referral endpoints: the customer's own code and attach, and Control configuration, review, revoke and reconciliation. */
@RestController
class ReferralController {
    private static final int MAX_FAILED = 10;
    private static final int WINDOW_MINUTES = 10;

    record AttachBody(@NotBlank @Size(max = 16) String code) {}

    record ProgramBody(@Min(0) long referrerRewardTenge, @Min(0) long refereeRewardTenge, @Min(0) long minOrderTenge,
                       @Min(1) @Max(1000) int maxRewardedPerReferrer, @Min(1) @Max(365) int rewardValidDays) {}

    record QualifyBody(@NotNull UUID orderId) {}

    record RevokeBody(@NotBlank @Size(max = 300) String reason) {}

    private final ReferralService referrals;
    private final MarketingEventService events;
    private final JdbcClient jdbc;

    ReferralController(ReferralService referrals, MarketingEventService events, JdbcClient jdbc) {
        this.referrals = referrals;
        this.events = events;
        this.jdbc = jdbc;
    }

    @GetMapping("/api/v1/me/marketing/referral")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    ReferralService.MyReferral mine(@AuthenticationPrincipal Jwt jwt) {
        return referrals.mine(jwt.getSubject());
    }

    @PostMapping("/api/v1/me/marketing/referral/attach")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void attach(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AttachBody body) {
        String subject = jwt.getSubject();
        if (events.recentCount("promo_code_rejected", subject, WINDOW_MINUTES) >= MAX_FAILED) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "promo_rate_limited", "Too many attempts, try again later");
        }
        try {
            referrals.attach(subject, body.code());
        } catch (PromoRejection r) {
            events.record("promo_code_rejected", "rejected:" + UUID.randomUUID(), subject, PromoService.SERVICE_ID, null, null, Map.of("reason", r.code()));
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, r.code(), r.getMessage());
        }
    }

    @GetMapping("/api/v1/control/marketing/referral/program")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ReferralService.Program program() {
        return referrals.program();
    }

    @PutMapping("/api/v1/control/marketing/referral/program")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ReferralService.Program updateProgram(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody ProgramBody b) {
        ReferralService.Program p = referrals.updateProgram(actor.getSubject(), new ReferralService.ProgramInput(b.referrerRewardTenge(),
                b.refereeRewardTenge(), b.minOrderTenge(), b.maxRewardedPerReferrer(), b.rewardValidDays()));
        ControlAudit.record(jdbc, actor, "marketing.referral.program", b.referrerRewardTenge() + "/" + b.refereeRewardTenge());
        return p;
    }

    @GetMapping("/api/v1/control/marketing/referrals")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ReferralService.ReferralView> list(@RequestParam(required = false) String status) {
        return referrals.list(status);
    }

    @PostMapping("/api/v1/control/marketing/referrals/qualify")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    Map<String, String> qualify(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody QualifyBody b) {
        String result = referrals.qualifyOrder(b.orderId());
        ControlAudit.record(jdbc, actor, "marketing.referral.qualify", b.orderId() + ":" + result);
        return Map.of("result", result);
    }

    @PostMapping("/api/v1/control/marketing/referrals/{id}/revoke")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ReferralService.ReferralView revoke(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody RevokeBody b) {
        ReferralService.ReferralView v = referrals.revoke(id, b.reason());
        ControlAudit.record(jdbc, actor, "marketing.referral.revoke", id);
        return v;
    }
}
