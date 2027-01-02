package com.zangar.homeservices.marketing.api.control;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import tools.jackson.databind.JsonNode;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignInput;
import com.zangar.homeservices.marketing.application.CampaignModels.CampaignView;
import com.zangar.homeservices.marketing.application.CampaignModels.HistoryEntry;
import com.zangar.homeservices.marketing.application.control.CampaignAdminService;

/** Control campaign management (role control + audience zangar-control-api, enforced by SecurityConfig). */
@RestController
@RequestMapping("/api/v1/control/marketing")
class CampaignControlController {
    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";
    private static final String MARKETING_APPROVE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_APPROVE')";
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    record CampaignBody(
            @NotBlank @Size(max = 120) String name,
            @NotBlank @Pattern(regexp = "acquisition|activation|retention|winback|awareness|slot_fill") String objective,
            @NotBlank @Pattern(regexp = "in_app_banner|push|sms|email|referral|google_ads|meta_ads|tiktok_ads|influencer|offline_qr|organic") String channel,
            List<@Pattern(regexp = "^[a-z][a-z-]{1,39}$") String> services,
            List<@Pattern(regexp = "^[a-z][a-z-]{1,39}$") String> cities,
            JsonNode audience, JsonNode creative,
            @Size(max = 300) String landingDeepLink,
            OffsetDateTime startsAt, OffsetDateTime endsAt,
            @Min(0) Long budgetTotalTenge, @Min(0) Long budgetDailyTenge,
            @Pattern(regexp = "platform|partner") String fundingSource, UUID partnerId) {
        CampaignInput toInput() {
            return new CampaignInput(name, objective, channel, services, cities, audience, creative,
                    landingDeepLink, startsAt, endsAt, budgetTotalTenge, budgetDailyTenge, fundingSource, partnerId);
        }
    }

    record ActionBody(@Size(max = 300) String note) {}

    private final CampaignAdminService campaigns;

    CampaignControlController(CampaignAdminService campaigns) {
        this.campaigns = campaigns;
    }

    @GetMapping("/campaigns")
    @PreAuthorize(MARKETING_READ)
    List<CampaignView> campaigns(@RequestParam(required = false) String status) {
        return campaigns.list(status);
    }

    @GetMapping("/campaigns/{id}")
    @PreAuthorize(MARKETING_READ)
    CampaignView campaign(@PathVariable UUID id) {
        return campaigns.get(id);
    }

    @GetMapping("/campaigns/{id}/history")
    @PreAuthorize(MARKETING_READ)
    List<HistoryEntry> history(@PathVariable UUID id) {
        return campaigns.history(id);
    }

    @PostMapping("/campaigns")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    CampaignView createCampaign(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CampaignBody body) {
        return campaigns.create(actor, body.toInput());
    }

    @PutMapping("/campaigns/{id}")
    @PreAuthorize(MARKETING_WRITE)
    CampaignView updateCampaign(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody CampaignBody body) {
        return campaigns.update(actor, id, body.toInput());
    }

    @PostMapping("/campaigns/{id}/submit")
    @PreAuthorize(MARKETING_WRITE)
    CampaignView submit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return campaigns.submit(actor, id);
    }

    @PostMapping("/campaigns/{id}/approve")
    @PreAuthorize(MARKETING_APPROVE)
    CampaignView approve(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody(required = false) ActionBody body) {
        return campaigns.approve(actor, id, body == null ? null : body.note());
    }

    @PostMapping("/campaigns/{id}/reject")
    @PreAuthorize(MARKETING_APPROVE)
    CampaignView reject(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody(required = false) ActionBody body) {
        return campaigns.reject(actor, id, body == null ? null : body.note());
    }

    @PostMapping("/campaigns/{id}/duplicate")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    CampaignView duplicate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return campaigns.duplicate(actor, id);
    }

    @PostMapping("/campaigns/{id}/actions/{action}")
    @PreAuthorize(MARKETING_WRITE)
    CampaignView act(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                     @PathVariable String action,
                     @Valid @RequestBody(required = false) ActionBody body) {
        return campaigns.act(actor, id, action, body == null ? null : body.note());
    }
}
