package com.zangar.homeservices.specialists.api.business;

import com.zangar.homeservices.specialists.application.SpecialistDtos.Schedule;
import com.zangar.homeservices.specialists.application.business.PartnerScheduleService;
import jakarta.validation.Valid;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOff;
import com.zangar.homeservices.specialists.application.SpecialistDtos.TimeOffInput;
import java.util.List;
import org.springframework.http.HttpStatus;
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

    @GetMapping("/partner/specialists/{id}/time-off")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<TimeOff> timeOff(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) { return service.timeOff(jwt.getSubject(), id); }

    @PostMapping("/partner/specialists/{id}/time-off")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @ResponseStatus(HttpStatus.CREATED)
    TimeOff addTimeOff(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody TimeOffInput body) {
        return service.addTimeOff(jwt.getSubject(), id, body);
    }

    @DeleteMapping("/partner/specialists/{id}/time-off/{timeOffId}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void removeTimeOff(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @PathVariable UUID timeOffId) {
        service.removeTimeOff(jwt.getSubject(), id, timeOffId);
    }

    @GetMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule schedule(@AuthenticationPrincipal Jwt jwt) { return service.schedule(jwt.getSubject()); }

    @PutMapping("/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Schedule replaceSchedule(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Schedule body) { return service.replaceSchedule(jwt.getSubject(), body); }
}
