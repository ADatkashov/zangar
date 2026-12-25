package com.zangar.homeservices.specialists.api;

import com.zangar.homeservices.specialists.application.SpecialistDtos.*;
import com.zangar.homeservices.specialists.application.SpecialistService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class SpecialistController {
    private final SpecialistService service;

    SpecialistController(SpecialistService service) {
        this.service = service;
    }

    @GetMapping("/partner/specialists/{id}/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule specialistSchedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.specialistSchedule(jwt.getSubject(), id);
    }

    @PutMapping("/partner/specialists/{id}/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule replaceSpecialistSchedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody Schedule body) {
        return service.replaceSpecialistSchedule(jwt.getSubject(), id, body);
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

    @GetMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule schedule(@AuthenticationPrincipal Jwt jwt) { return service.schedule(jwt.getSubject()); }

    @PutMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule replaceSchedule(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Schedule body) { return service.replaceSchedule(jwt.getSubject(), body); }

    @GetMapping("/pro/me")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProMeView proMe(@AuthenticationPrincipal Jwt jwt) { return service.proMe(jwt.getSubject()); }

    /** B13: accept a company invitation with the account's verified phone (auto-link, idempotent). */
    @PostMapping("/pro/invite/accept")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProMeView acceptInvite(@AuthenticationPrincipal Jwt jwt) { return service.acceptInvite(jwt.getSubject()); }

    @PutMapping("/pro/availability")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProMeView proAvailability(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AvailabilityInput body) {
        return service.setProAvailability(jwt.getSubject(), body);
    }

    @GetMapping("/pro/schedule")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    Schedule proSchedule(@AuthenticationPrincipal Jwt jwt) { return service.proSchedule(jwt.getSubject()); }
}
