package com.zangar.beauty.partner.api.control;

import com.zangar.beauty.partner.application.ControlPartnerService;
import com.zangar.beauty.partner.application.PartnerCreate;
import com.zangar.beauty.partner.domain.PartnerView;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
public class ControlPartnerController {
    private final ControlPartnerService partners;

    public ControlPartnerController(ControlPartnerService partners) {
        this.partners = partners;
    }

    @PostMapping("/api/v1/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control') and @operators.can(authentication, 'CATALOG_WRITE')")
    ResponseEntity<PartnerView> create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PartnerCreate body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(partners.create(jwt, body));
    }
}
