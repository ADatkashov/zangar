package com.zangar.homeservices.marketing.api.control;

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
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.PromoModels.PromoInput;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.application.PromoModels.RedemptionView;
import com.zangar.homeservices.marketing.application.control.PromoAdminService;
import com.zangar.homeservices.marketing.application.control.PromoEditService;

/** Control promo codes: list, creation, card, edit, deactivation, re-activation and redemptions (slots 085, 086). */
@RestController
@RequestMapping("/api/v1/control/marketing")
class PromoControlController {
    private static final String MARKETING_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_READ')";

    private static final String MARKETING_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'MARKETING_WRITE')";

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
            @Pattern(regexp = "platform|partner|shared|BUSINESS|ZANGAR|SHARED") String funding,
            @Min(1) @Max(9999) Integer platformShareBps, Boolean stackable, UUID campaignId) {
        PromoInput toInput() {
            return new PromoInput(code, kind, value, audienceRule, serviceCode, partnerId, personalSubject,
                    minOrderTenge, maxDiscountTenge, startsAt, endsAt, totalLimit, perUserLimit, budgetTenge, funding,
                    platformShareBps, stackable, campaignId);
        }
    }

    record EditBody(@NotBlank @Pattern(regexp = "fixed|percent") String kind, @Min(1) long value,
                    @Pattern(regexp = "any|first_order|repeat_order") String audienceRule,
                    @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String serviceCode, @Min(0) Long minOrderTenge, @Min(1) Long maxDiscountTenge,
                    @NotNull OffsetDateTime startsAt, @NotNull OffsetDateTime endsAt, @Min(1) Integer totalLimit,
                    @Min(1) @Max(1000) Integer perUserLimit, @Min(1) Long budgetTenge, Boolean stackable) {}

    private final PromoAdminService promos;

    PromoControlController(PromoAdminService promos) {
        this.promos = promos;
    }

    @GetMapping("/promos")
    @PreAuthorize(MARKETING_READ)
    List<PromoView> promos() {
        return promos.list();
    }

    @PostMapping("/promos")
    @PreAuthorize(MARKETING_WRITE)
    @ResponseStatus(HttpStatus.CREATED)
    PromoView createPromo(@AuthenticationPrincipal Jwt actor, @Valid @RequestBody PromoBody body) {
        return promos.create(actor, body.toInput());
    }

    @GetMapping("/promos/{id}")
    @PreAuthorize(MARKETING_READ)
    PromoView get(@PathVariable UUID id) {
        return promos.get(id);
    }

    @PutMapping("/promos/{id}")
    @PreAuthorize(MARKETING_WRITE)
    PromoView edit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody EditBody b) {
        return promos.edit(actor, id, new PromoEditService.Edit(b.kind(), b.value(), b.audienceRule(), b.serviceCode(), b.minOrderTenge(), b.maxDiscountTenge(),
                b.startsAt(), b.endsAt(), b.totalLimit(), b.perUserLimit(), b.budgetTenge(), b.stackable()));
    }

    @PostMapping("/promos/{id}/activate")
    @PreAuthorize(MARKETING_WRITE)
    PromoView activate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return promos.activate(actor, id);
    }

    @PostMapping("/promos/{id}/deactivate")
    @PreAuthorize(MARKETING_WRITE)
    PromoView deactivate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        return promos.deactivate(actor, id);
    }

    @GetMapping("/promos/{id}/redemptions")
    @PreAuthorize(MARKETING_READ)
    List<RedemptionView> redemptions(@PathVariable UUID id) {
        return promos.redemptions(id);
    }
}
