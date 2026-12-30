package com.zangar.homeservices.marketing.api.business;

import jakarta.validation.Valid;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.net.URI;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import com.zangar.homeservices.marketing.application.PromoModels.PromoView;
import com.zangar.homeservices.marketing.application.PromoModels.RedemptionView;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingModels.PartnerPromoInput;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingModels.PartnerStats;
import com.zangar.homeservices.marketing.application.business.PartnerMarketingService;

/** A company's own marketing figures and partner-funded promo codes. */
@RestController
@RequestMapping("/api/v1/partner/marketing")
class PartnerMarketingController {
    private static final String BUSINESS = "hasAuthority('ROLE_business')";

    record PromoBody(
            @NotBlank @Size(min = 3, max = 32) String code,
            @NotBlank @Pattern(regexp = "fixed|percent") String kind,
            @Min(1) long value,
            @Pattern(regexp = "any|first_order|repeat_order") String audienceRule,
            @Min(0) Long minOrderTenge, @Min(1) Long maxDiscountTenge,
            @NotNull OffsetDateTime startsAt, @NotNull OffsetDateTime endsAt,
            @Min(1) Integer totalLimit, @Min(1) @Max(1000) Integer perUserLimit, @Min(1) Long budgetTenge) {
        PartnerPromoInput toInput() {
            return new PartnerPromoInput(code, kind, value, audienceRule, minOrderTenge, maxDiscountTenge, startsAt, endsAt,
                    totalLimit, perUserLimit, budgetTenge);
        }
    }

    private final PartnerMarketingService service;

    PartnerMarketingController(PartnerMarketingService service) {
        this.service = service;
    }

    @GetMapping("/stats")
    @PreAuthorize(BUSINESS)
    PartnerStats stats(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) OffsetDateTime from,
                       @RequestParam(required = false) OffsetDateTime to) {
        return service.stats(jwt.getSubject(), from, to);
    }

    @GetMapping("/promos")
    @PreAuthorize(BUSINESS)
    List<PromoView> promos(@AuthenticationPrincipal Jwt jwt) {
        return service.promos(jwt.getSubject());
    }

    @PostMapping("/promos")
    @PreAuthorize(BUSINESS)
    ResponseEntity<PromoView> create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PromoBody body) {
        PromoView p = service.create(jwt.getSubject(), body.toInput());
        return ResponseEntity.created(URI.create("/api/v1/partner/marketing/promos/" + p.id())).body(p);
    }

    @PostMapping("/promos/{id}/deactivate")
    @PreAuthorize(BUSINESS)
    PromoView deactivate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.deactivate(jwt.getSubject(), id);
    }

    @GetMapping("/promos/{id}/redemptions")
    @PreAuthorize(BUSINESS)
    List<RedemptionView> redemptions(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.redemptions(jwt.getSubject(), id);
    }
}
