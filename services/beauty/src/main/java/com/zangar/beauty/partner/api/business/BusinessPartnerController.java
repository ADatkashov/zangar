package com.zangar.beauty.partner.api.business;

import com.zangar.beauty.partner.application.BusinessPartnerService;
import com.zangar.beauty.partner.domain.PartnerView;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class BusinessPartnerController {
    private final BusinessPartnerService partners;

    public BusinessPartnerController(BusinessPartnerService partners) {
        this.partners = partners;
    }

    @GetMapping("/api/v1/partner/me")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    PartnerView me(@AuthenticationPrincipal Jwt jwt) {
        return partners.me(jwt);
    }
}
