package com.zangar.beauty.appointment.api.business;

import com.zangar.beauty.appointment.application.ServiceSpecialistService;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.shared.Routed;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import java.util.List;
import java.util.UUID;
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
public class BusinessServiceSpecialistController {
    private final ServiceSpecialistService links;
    private final TenantAccess tenants;

    public BusinessServiceSpecialistController(ServiceSpecialistService links, TenantAccess tenants) {
        this.links = links;
        this.tenants = tenants;
    }

    /** An empty list: every specialist performs the service. */
    public record ServiceSpecialists(@NotNull @Size(max = 200) List<@NotNull UUID> specialistIds) {}

    @GetMapping("/api/v1/partner/services/{id}/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceSpecialists specialists(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return new ServiceSpecialists(links.specialists(tenants.partnerOf(jwt).id(), id));
    }

    @PutMapping("/api/v1/partner/services/{id}/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ServiceSpecialists replace(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id,
                               @Valid @RequestBody ServiceSpecialists body) {
        return new ServiceSpecialists(links.replace(tenants.partnerOf(jwt).id(), id, body.specialistIds()));
    }
}
