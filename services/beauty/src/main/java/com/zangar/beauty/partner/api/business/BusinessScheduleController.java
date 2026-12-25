package com.zangar.beauty.partner.api.business;

import com.zangar.beauty.partner.application.BusinessScheduleService;
import com.zangar.beauty.partner.application.ScheduleWrite;
import com.zangar.beauty.partner.domain.ScheduleDay;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class BusinessScheduleController {
    private final BusinessScheduleService schedules;

    public BusinessScheduleController(BusinessScheduleService schedules) {
        this.schedules = schedules;
    }

    @GetMapping("/api/v1/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional(readOnly = true)
    List<ScheduleDay> schedule(@AuthenticationPrincipal Jwt jwt) {
        return schedules.schedule(jwt);
    }

    @PutMapping("/api/v1/partner/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> replaceSchedule(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody ScheduleWrite body) {
        schedules.replace(jwt, body);
        return ResponseEntity.noContent().build();
    }
}
