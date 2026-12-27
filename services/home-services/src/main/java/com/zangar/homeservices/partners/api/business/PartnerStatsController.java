package com.zangar.homeservices.partners.api.business;

import com.zangar.homeservices.partners.application.PartnerDtos.*;
import com.zangar.homeservices.partners.application.PartnerStatsService;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1")
class PartnerStatsController {
    private final PartnerStatsService service;

    PartnerStatsController(PartnerStatsService service) {
        this.service = service;
    }

    @GetMapping("/partner/services/{id}/stats")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceStatsView serviceStats(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.serviceStats(jwt.getSubject(), id);
    }

    @GetMapping("/partner/team-stats")
    @PreAuthorize("hasAuthority('ROLE_business')")
    TeamStatsView teamStats(@AuthenticationPrincipal Jwt jwt, @RequestParam(required = false) String from,
                            @RequestParam(required = false) String to) {
        return service.teamStats(jwt.getSubject(), from, to);
    }

    @GetMapping("/partner/specialists/{id}/stats")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistStatsView specialistStats(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return service.specialistStats(jwt.getSubject(), id);
    }
}
