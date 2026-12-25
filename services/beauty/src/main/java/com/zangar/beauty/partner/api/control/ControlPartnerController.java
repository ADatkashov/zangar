package com.zangar.beauty.partner.api.control;

import com.zangar.beauty.partner.application.ControlPartnerService;
import com.zangar.beauty.partner.application.PartnerCreate;
import com.zangar.beauty.partner.domain.PartnerView;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class ControlPartnerController {
    private final ControlPartnerService partners;

    public ControlPartnerController(ControlPartnerService partners) {
        this.partners = partners;
    }

    @GetMapping("/api/v1/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional(readOnly = true)
    List<PartnerView> partners() {
        return partners.partners();
    }

    @PostMapping("/api/v1/control/partners")
    @PreAuthorize("hasAuthority('ROLE_control')")
    @Transactional
    ResponseEntity<PartnerView> create(@Valid @RequestBody PartnerCreate body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(partners.create(body));
    }
}
