package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.CampaignService;
import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.MarketingOverviewService;
import com.zangar.homeservices.marketing.application.PromoService;
import com.zangar.homeservices.marketing.domain.MarketingEvents;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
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
import tools.jackson.databind.JsonNode;

/** Marketing Center API for ZANGAR Control (role control + audience zangar-control-api, enforced by SecurityConfig). */
@RestController
@RequestMapping("/api/v1/control/marketing")
class MarketingControlController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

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
        CampaignService.CampaignInput toInput() {
            return new CampaignService.CampaignInput(name, objective, channel, services, cities, audience, creative,
                    landingDeepLink, startsAt, endsAt, budgetTotalTenge, budgetDailyTenge, fundingSource, partnerId);
        }
    }

    record ActionBody(@Size(max = 300) String note) {}

    record FlagBody(@NotNull Boolean enabled) {}

    record PromoBody(
            @NotBlank @Size(min = 3, max = 32) String code,
            @NotBlank @Pattern(regexp = "fixed|percent") String kind,
            @Min(1) long value,
            @Pattern(regexp = "any|first_order|repeat_order") String audienceRule,
            @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String serviceCode,
            UUID partnerId,
            @Size(max = 128) String personalSubject,
            @Min(0) Long minOrderTenge, @Min(1) Long maxDiscountTenge,
            @NotNull OffsetDateTime startsAt, @NotNull OffsetDateTime endsAt,
            @Min(1) Integer totalLimit, @Min(1) @Max(1000) Integer perUserLimit, @Min(1) Long budgetTenge,
            @Pattern(regexp = "platform|partner|shared") String funding,
            @Min(1) @Max(9999) Integer platformShareBps, Boolean stackable, UUID campaignId) {
        PromoService.PromoInput toInput() {
            return new PromoService.PromoInput(code, kind, value, audienceRule, serviceCode, partnerId, personalSubject,
                    minOrderTenge, maxDiscountTenge, startsAt, endsAt, totalLimit, perUserLimit, budgetTenge, funding,
                    platformShareBps, stackable, campaignId);
        }
    }

    record EventDefinitionView(String name, int version, String source, List<String> properties) {}

    private final CampaignService campaigns;
    private final PromoService promos;
    private final MarketingFlags flags;
    private final MarketingOverviewService overview;
    private final JdbcClient jdbc;

    MarketingControlController(CampaignService campaigns, PromoService promos, MarketingFlags flags,
                               MarketingOverviewService overview, JdbcClient jdbc) {
        this.campaigns = campaigns;
        this.promos = promos;
        this.flags = flags;
        this.overview = overview;
        this.jdbc = jdbc;
    }

    // ---- dashboard + configuration ----------------------------------------------------------------------------------

    @GetMapping("/overview")
    @PreAuthorize("hasAuthority('ROLE_control')")
    MarketingOverviewService.Overview overview(@RequestParam(required = false) OffsetDateTime from, @RequestParam(required = false) OffsetDateTime to) {
        OffsetDateTime end = to == null ? OffsetDateTime.now().plusDays(1) : to;
        OffsetDateTime start = from == null ? end.minusDays(31) : from;
        if (!end.isAfter(start) || java.time.Duration.between(start, end).toDays() > 366) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_period", "The reporting period is invalid");
        }
        return overview.overview(start, end);
    }

    @GetMapping("/flags")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<MarketingFlags.Flag> flags() {
        return flags.list();
    }

    @PutMapping("/flags/{key}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    MarketingFlags.Flag setFlag(@AuthenticationPrincipal Jwt actor, @PathVariable String key, @Valid @RequestBody FlagBody body) {
        MarketingFlags.Flag f = flags.set(key, body.enabled(), actor.getSubject());
        ControlAudit.record(jdbc, actor, "marketing.flag." + (body.enabled() ? "enable" : "disable"), key);
        return f;
    }

    @GetMapping("/events/catalog")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<EventDefinitionView> eventCatalog() {
        return MarketingEvents.all().stream()
                .map(d -> new EventDefinitionView(d.name(), d.version(), d.source(), d.allowedProps().stream().sorted().toList())).toList();
    }

    // ---- campaigns ----------------------------------------------------------------------------------------------------

    @GetMapping("/campaigns")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<CampaignService.CampaignView> campaigns(@RequestParam(required = false) String status) {
        flags.require("marketing.campaigns");
        if (status != null && !status.matches("DRAFT|SCHEDULED|ACTIVE|PAUSED|COMPLETED|ARCHIVED|CANCELLED|FAILED")) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_status", "Unknown campaign status");
        }
        return campaigns.list(status, null);
    }

    @GetMapping("/campaigns/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    CampaignService.CampaignView campaign(@PathVariable UUID id) {
        flags.require("marketing.campaigns");
        return campaigns.get(id);
    }

    @GetMapping("/campaigns/{id}/history")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<CampaignService.HistoryEntry> history(@PathVariable UUID id) {
        flags.require("marketing.campaigns");
        campaigns.get(id);
        return campaigns.history(id);
    }

    @PostMapping("/campaigns")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    CampaignService.CampaignView createCampaign(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody CampaignBody body) {
        flags.require("marketing.campaigns");
        CampaignService.CampaignView c = campaigns.create(actor.getSubject(), body.toInput());
        ControlAudit.record(jdbc, actor, "marketing.campaign.create", c.id());
        return c;
    }

    @PutMapping("/campaigns/{id}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    CampaignService.CampaignView updateCampaign(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody CampaignBody body) {
        flags.require("marketing.campaigns");
        CampaignService.CampaignView c = campaigns.update(actor.getSubject(), id, body.toInput());
        ControlAudit.record(jdbc, actor, "marketing.campaign.update", id);
        return c;
    }

    @PostMapping("/campaigns/{id}/submit")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    CampaignService.CampaignView submit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        flags.require("marketing.campaigns");
        ControlAudit.record(jdbc, actor, "marketing.campaign.submit", id);
        return campaigns.submit(actor.getSubject(), id);
    }

    @PostMapping("/campaigns/{id}/approve")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    CampaignService.CampaignView approve(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody(required = false) ActionBody body) {
        flags.require("marketing.campaigns");
        ControlAudit.record(jdbc, actor, "marketing.campaign.approve", id);
        return campaigns.review(actor.getSubject(), id, true, body == null ? null : body.note());
    }

    @PostMapping("/campaigns/{id}/reject")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    CampaignService.CampaignView reject(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody(required = false) ActionBody body) {
        flags.require("marketing.campaigns");
        ControlAudit.record(jdbc, actor, "marketing.campaign.reject", id);
        return campaigns.review(actor.getSubject(), id, false, body == null ? null : body.note());
    }

    @PostMapping("/campaigns/{id}/duplicate")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    CampaignService.CampaignView duplicate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        flags.require("marketing.campaigns");
        CampaignService.CampaignView c = campaigns.duplicate(actor.getSubject(), id);
        ControlAudit.record(jdbc, actor, "marketing.campaign.duplicate", c.id());
        return c;
    }

    @PostMapping("/campaigns/{id}/actions/{action}")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    CampaignService.CampaignView act(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id,
                                     @PathVariable String action,
                                     @Valid @RequestBody(required = false) ActionBody body) {
        flags.require("marketing.campaigns");
        CampaignService.CampaignView c = campaigns.act(actor.getSubject(), id, action, body == null ? null : body.note());
        ControlAudit.record(jdbc, actor, "marketing.campaign." + action, id);
        return c;
    }

    // ---- promo codes ------------------------------------------------------------------------------------------------

    @GetMapping("/promos")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<PromoService.PromoView> promos() {
        flags.require("marketing.promo_codes");
        return promos.list(null);
    }

    @PostMapping("/promos")
    @PreAuthorize(CATALOG_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    PromoService.PromoView createPromo(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody PromoBody body) {
        flags.require("marketing.promo_codes");
        PromoService.PromoView p = promos.create(actor.getSubject(), body.toInput());
        ControlAudit.record(jdbc, actor, "marketing.promo.create", p.id());
        return p;
    }

    @PostMapping("/promos/{id}/deactivate")
    @PreAuthorize(CATALOG_WRITE)
    @Transactional
    PromoService.PromoView deactivate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        flags.require("marketing.promo_codes");
        PromoService.PromoView p = promos.deactivate(id, null);
        ControlAudit.record(jdbc, actor, "marketing.promo.deactivate", id);
        return p;
    }

    @GetMapping("/promos/{id}/redemptions")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<PromoService.RedemptionView> redemptions(@PathVariable UUID id) {
        flags.require("marketing.promo_codes");
        promos.view(id);
        return promos.redemptions(id, null);
    }
}
