package com.zangar.beauty.appointment.api.pro;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.appointment.application.SpecialistScheduleService;
import com.zangar.beauty.appointment.domain.SpecialistScheduleView;
import com.zangar.beauty.security.TenantAccess;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.SPECIALIST)
public class ProScheduleController {
    private final SpecialistScheduleService schedules;
    private final TenantAccess tenants;

    public ProScheduleController(SpecialistScheduleService schedules, TenantAccess tenants) {
        this.schedules = schedules;
        this.tenants = tenants;
    }

    @GetMapping("/api/v1/pro/schedule")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    SpecialistScheduleView schedule(@AuthenticationPrincipal Jwt jwt) {
        var own = tenants.specialistOf(jwt);
        return schedules.schedule(own.partnerId(), own.id());
    }
}
