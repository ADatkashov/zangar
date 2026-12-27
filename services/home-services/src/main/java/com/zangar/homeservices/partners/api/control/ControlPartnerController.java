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
import org.springframework.web.bind.annotation.*;

/** Control's company list and registration. */
@RestController
@RequestMapping("/api/v1")
class ControlPartnerController {
    private final ControlPartnerService service;

    ControlPartnerController(ControlPartnerService service) {
        this.service = service;
    }

    @GetMapping("/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<ControlPartnerView> controlPartners() { return service.controlPartners(); }

    @PostMapping("/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    ResponseEntity<PartnerView> createPartner(@Valid @RequestBody CreatePartner body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.createPartner(body));
    }
}
