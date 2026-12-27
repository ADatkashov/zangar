package com.zangar.homeservices.booking.api.pro;

import com.zangar.homeservices.booking.application.Dtos.*;
import com.zangar.homeservices.booking.application.pro.ProJobService;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The specialist's jobs; the specialist is resolved server-side from the token subject. */
@RestController
@RequestMapping("/api/v1")
class ProJobController {
    private final ProJobService service;

    ProJobController(ProJobService service) {
        this.service = service;
    }

    @GetMapping("/pro/jobs")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    List<ProJobView> proJobs(@AuthenticationPrincipal Jwt jwt) { return service.proJobs(jwt.getSubject()); }

    @PostMapping("/pro/jobs/{id}/accept")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView accept(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "accept"); }

    @PostMapping("/pro/jobs/{id}/decline")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView proDecline(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                          @RequestBody(required = false) @Valid ProDeclineRequest body) { return service.proDecline(jwt.getSubject(), id, body); }

    @PostMapping("/pro/jobs/{id}/depart")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView depart(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "depart"); }

    @PostMapping("/pro/jobs/{id}/arrive")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView arrive(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "arrive"); }

    @PostMapping("/pro/jobs/{id}/start")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView start(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "start"); }

    @PostMapping("/pro/jobs/{id}/complete")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ProJobView complete(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.proAct(jwt.getSubject(), id, "complete"); }
}
