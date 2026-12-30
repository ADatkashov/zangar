package com.zangar.beauty.partner.api.business;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.partner.application.BusinessPartnerService;
import com.zangar.beauty.partner.application.PartnerProfileWrite;
import com.zangar.beauty.partner.domain.PartnerView;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@Routed(Routed.By.MEMBER)
public class BusinessPartnerController {
    private final BusinessPartnerService partners;

    public BusinessPartnerController(BusinessPartnerService partners) {
        this.partners = partners;
    }

    @GetMapping("/api/v1/partner/me")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerView me(@AuthenticationPrincipal Jwt jwt) {
        return partners.me(jwt);
    }

    @PutMapping("/api/v1/partner/me")
    @PreAuthorize("hasAuthority('ROLE_business')")
    PartnerView update(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PartnerProfileWrite body) {
        return partners.update(jwt, body);
    }
}
