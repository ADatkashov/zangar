package com.zangar.homeservices.specialists.api.pro;

import com.zangar.homeservices.specialists.application.SpecialistDtos.*;
import com.zangar.homeservices.specialists.application.pro.ProSpecialistService;
import jakarta.validation.Valid;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The calling specialist's own account. */
@RestController
@RequestMapping("/api/v1")
class ProSpecialistController {
    private final ProSpecialistService service;

    ProSpecialistController(ProSpecialistService service) {
        this.service = service;
    }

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

    @GetMapping("/pro/time-off")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    java.util.List<TimeOff> timeOff(@AuthenticationPrincipal Jwt jwt) { return service.timeOff(jwt.getSubject()); }

    @PostMapping("/pro/time-off")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @ResponseStatus(org.springframework.http.HttpStatus.CREATED)
    TimeOff addTimeOff(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody TimeOffInput body) {
        return service.addTimeOff(jwt.getSubject(), body);
    }

    @DeleteMapping("/pro/time-off/{timeOffId}")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @ResponseStatus(org.springframework.http.HttpStatus.NO_CONTENT)
    void removeTimeOff(@AuthenticationPrincipal Jwt jwt, @PathVariable java.util.UUID timeOffId) {
        service.removeTimeOff(jwt.getSubject(), timeOffId);
    }

    @GetMapping("/pro/schedule")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProSchedule proSchedule(@AuthenticationPrincipal Jwt jwt) { return service.proSchedule(jwt.getSubject()); }
}
