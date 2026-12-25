package com.zangar.homeservices.specialists.api.business;

import com.zangar.homeservices.specialists.application.SpecialistDtos.Schedule;
import com.zangar.homeservices.specialists.application.business.PartnerScheduleService;
import jakarta.validation.Valid;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Working hours of the company and of its specialists. */
@RestController
@RequestMapping("/api/v1")
class BusinessScheduleController {
    private final PartnerScheduleService service;

    BusinessScheduleController(PartnerScheduleService service) {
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

    @GetMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule schedule(@AuthenticationPrincipal Jwt jwt) { return service.schedule(jwt.getSubject()); }

    @PutMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule replaceSchedule(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Schedule body) { return service.replaceSchedule(jwt.getSubject(), body); }
}
