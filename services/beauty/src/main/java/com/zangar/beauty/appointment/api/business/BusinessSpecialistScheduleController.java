package com.zangar.beauty.appointment.api.business;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.appointment.application.SpecialistScheduleService;
import com.zangar.beauty.appointment.domain.SpecialistScheduleView;
import com.zangar.beauty.appointment.domain.SpecialistWeek;
import com.zangar.beauty.appointment.domain.WorkingDay;
import com.zangar.beauty.security.TenantAccess;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import java.util.List;
import java.util.UUID;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.MEMBER)
public class BusinessSpecialistScheduleController {
    private final SpecialistScheduleService schedules;
    private final TenantAccess tenants;

    public BusinessSpecialistScheduleController(SpecialistScheduleService schedules, TenantAccess tenants) {
        this.schedules = schedules;
        this.tenants = tenants;
    }

    public record SpecialistScheduleWrite(@NotNull List<WorkingDay> days, @NotNull List<WorkingDay> breaks) {}

    @GetMapping("/api/v1/partner/specialists/{id}/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistScheduleView schedule(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return schedules.schedule(tenants.partnerOf(jwt).id(), id);
    }

    @PutMapping("/api/v1/partner/specialists/{id}/schedule")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> replace(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                                 @Valid @RequestBody SpecialistScheduleWrite body) {
        schedules.replace(tenants.partnerOf(jwt).id(), id, new SpecialistWeek(body.days(), body.breaks()));
        return ResponseEntity.noContent().build();
    }
}
