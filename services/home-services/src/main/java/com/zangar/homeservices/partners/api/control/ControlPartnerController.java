package com.zangar.homeservices.partners.api.control;

import com.zangar.homeservices.partners.application.ControlPartnerService;
import com.zangar.homeservices.partners.application.PartnerDtos.ControlPartnerView;
import com.zangar.homeservices.partners.application.PartnerDtos.CreatePartner;
import com.zangar.homeservices.partners.application.PartnerDtos.PartnerView;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Control's company list and registration. */
@RestController
@RequestMapping("/api/v1")
class ControlPartnerController {
    private static final String ORDERS_READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'ORDERS_READ')";
    private static final String PARTNERS_MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'PARTNERS_MANAGE')";

    private final ControlPartnerService service;

    ControlPartnerController(ControlPartnerService service) {
        this.service = service;
    }

    @GetMapping("/control/partners")
    @PreAuthorize(ORDERS_READ)
    List<ControlPartnerView> controlPartners() { return service.controlPartners(); }

    @PostMapping("/control/partners")
    @PreAuthorize(PARTNERS_MANAGE)
    ResponseEntity<PartnerView> createPartner(@AuthenticationPrincipal Jwt actor,
                                              @Valid @RequestBody CreatePartner body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.createPartner(actor, body));
    }
}
