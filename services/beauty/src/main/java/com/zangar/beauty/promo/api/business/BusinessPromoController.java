package com.zangar.beauty.promo.api.business;

import com.zangar.beauty.promo.application.PromoSwitch;
import com.zangar.beauty.promo.application.SalonPromoService;
import com.zangar.beauty.promo.domain.PromoCodeView;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.shared.Routed;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

/** The salon's promo codes. Every member of the salon account manages them (Beauty has no separate staff roles). */
@RestController
@Routed(Routed.By.MEMBER)
public class BusinessPromoController {
    private final SalonPromoService promos;
    private final PromoSwitch feature;
    private final TenantAccess tenants;

    public BusinessPromoController(SalonPromoService promos, PromoSwitch feature, TenantAccess tenants) {
        this.promos = promos;
        this.feature = feature;
        this.tenants = tenants;
    }

    public record PromoCodeList(boolean enabled, List<PromoCodeView> items) {}

    public record PromoCodeWrite(
            @NotBlank @Size(max = 32) String code,
            @NotBlank String kind,
            @NotNull Long value,
            String audienceRule,
            Long minOrderTenge,
            Long maxDiscountTenge,
            @NotNull OffsetDateTime startsAt,
            @NotNull OffsetDateTime endsAt,
            Integer totalLimit,
            Integer perUserLimit,
            Long budgetTenge,
            String funding) {}

    @GetMapping("/api/v1/partner/promo-codes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PromoCodeList list(@AuthenticationPrincipal Jwt jwt,
                       @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authorization) {
        var partner = tenants.partnerOf(jwt);
        return new PromoCodeList(feature.enabled(authorization), promos.list(partner.id()));
    }

    @PostMapping("/api/v1/partner/promo-codes")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<PromoCodeView> create(
            @AuthenticationPrincipal Jwt jwt,
            @RequestHeader(value = HttpHeaders.AUTHORIZATION, required = false) String authorization,
            @Valid @RequestBody PromoCodeWrite body) {
        var draft = new SalonPromoService.Draft(body.code(), body.kind(), body.value(), body.audienceRule(),
                body.minOrderTenge(), body.maxDiscountTenge(), body.startsAt(), body.endsAt(), body.totalLimit(),
                body.perUserLimit(), body.budgetTenge(), body.funding());
        var created = promos.create(authorization, tenants.partnerOf(jwt).id(), jwt.getSubject(), draft);
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }

    @PostMapping("/api/v1/partner/promo-codes/{id}/deactivate")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PromoCodeView deactivate(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return promos.deactivate(tenants.partnerOf(jwt).id(), id);
    }
}
