package com.zangar.homeservices.specialists.api.business;

import com.zangar.homeservices.specialists.application.SpecialistDtos.*;
import com.zangar.homeservices.specialists.application.business.SpecialistRosterService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The company's own specialists. */
@RestController
@RequestMapping("/api/v1")
class BusinessSpecialistController {
    private final SpecialistRosterService service;

    BusinessSpecialistController(SpecialistRosterService service) {
        this.service = service;
    }

    @GetMapping("/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<SpecialistView> specialists(@AuthenticationPrincipal Jwt jwt) { return service.specialists(jwt.getSubject()); }

    @PostMapping("/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<SpecialistView> partnerCreateSpecialist(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody PartnerCreateSpecialist body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.partnerCreateSpecialist(jwt.getSubject(), body));
    }

    @PostMapping("/partner/specialists/invite")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<SpecialistView> inviteSpecialist(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody InviteSpecialist body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.inviteSpecialist(jwt.getSubject(), body));
    }

    @PostMapping("/partner/specialists/{id}/invite/resend")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistView resendInvite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.resendInvite(jwt.getSubject(), id);
    }

    @PutMapping("/partner/specialists/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistView updateSpecialist(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody UpdateSpecialist body) {
        return service.updateSpecialist(jwt.getSubject(), id, body);
    }
}
