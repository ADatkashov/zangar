package com.zangar.homeservices.marketing.api.control;

import com.zangar.homeservices.marketing.application.MarketingFlags;
import com.zangar.homeservices.marketing.application.PromoEditService;
import com.zangar.homeservices.marketing.application.PromoService;
import com.zangar.homeservices.web.ControlAudit;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Promo code card, edit and re-activation (slots 085, 086). Creation, listing and deactivation stay on {@link MarketingControlController}. */
@RestController
@RequestMapping("/api/v1/control/marketing/promos/{id}")
class ControlPromoEditController {
    private static final String CATALOG_WRITE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')";

    record EditBody(@NotBlank @Pattern(regexp = "fixed|percent") String kind, @Min(1) long value,
                    @Pattern(regexp = "any|first_order|repeat_order") String audienceRule,
                    @Pattern(regexp = "^[a-z][a-z-]{1,39}$") String serviceCode, @Min(0) Long minOrderTenge, @Min(1) Long maxDiscountTenge,
                    @NotNull OffsetDateTime startsAt, @NotNull OffsetDateTime endsAt, @Min(1) Integer totalLimit,
                    @Min(1) @Max(1000) Integer perUserLimit, @Min(1) Long budgetTenge, Boolean stackable) {}

    private final PromoEditService edits;
    private final PromoService promos;
    private final MarketingFlags flags;
    private final JdbcClient jdbc;

    ControlPromoEditController(PromoEditService edits, PromoService promos, MarketingFlags flags, JdbcClient jdbc) {
        this.edits = edits;
        this.promos = promos;
        this.flags = flags;
        this.jdbc = jdbc;
    }

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_control')")
    PromoService.PromoView get(@PathVariable UUID id) {
        flags.require("marketing.promo_codes");
        return promos.view(id);
    }

    @PutMapping
    @PreAuthorize(CATALOG_WRITE)
    @Transactional
    PromoService.PromoView edit(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id, @Valid @RequestBody EditBody b) {
        flags.require("marketing.promo_codes");
        var p = edits.edit(id, new PromoEditService.Edit(b.kind(), b.value(), b.audienceRule(), b.serviceCode(), b.minOrderTenge(), b.maxDiscountTenge(),
                b.startsAt(), b.endsAt(), b.totalLimit(), b.perUserLimit(), b.budgetTenge(), b.stackable()));
        ControlAudit.record(jdbc, actor, "marketing.promo.update", id);
        return p;
    }

    @PostMapping("/activate")
    @PreAuthorize(CATALOG_WRITE)
    @Transactional
    PromoService.PromoView activate(@AuthenticationPrincipal Jwt actor, @PathVariable UUID id) {
        flags.require("marketing.promo_codes");
        var p = edits.activate(id);
        ControlAudit.record(jdbc, actor, "marketing.promo.activate", id);
        return p;
    }
}
