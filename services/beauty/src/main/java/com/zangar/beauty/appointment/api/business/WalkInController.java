package com.zangar.beauty.appointment.api.business;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.appointment.application.WalkInService;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.security.TenantAccess;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestHeader;
import org.springframework.web.bind.annotation.RestController;

@RestController
@Routed(Routed.By.MEMBER)
public class WalkInController {
    private final WalkInService walkIns;
    private final TenantAccess tenants;

    public WalkInController(WalkInService walkIns, TenantAccess tenants) {
        this.walkIns = walkIns;
        this.tenants = tenants;
    }

    public record WalkInWrite(
            @NotEmpty List<UUID> serviceIds,
            UUID specialistId,
            @NotNull OffsetDateTime slotStart,
            @NotBlank @Size(max = 120) String clientName,
            @Size(max = 32) String clientPhone) {}

    @PostMapping("/api/v1/partner/appointments")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<AppointmentView> create(
            @AuthenticationPrincipal Jwt jwt,
            @RequestHeader(value = "Idempotency-Key", required = false) String key,
            @Valid @RequestBody WalkInWrite body) {
        var request = CreateAppointment.of(null, body.serviceIds(), body.specialistId(), body.slotStart());
        var created = walkIns.create(tenants.partnerOf(jwt).id(), jwt.getSubject(), key, request,
                body.clientName(), body.clientPhone());
        return ResponseEntity.status(HttpStatus.CREATED).body(created);
    }
}
