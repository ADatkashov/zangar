package com.zangar.beauty.partner.api.business;

import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.partner.application.AvailabilityWrite;
import com.zangar.beauty.partner.application.BusinessSpecialistService;
import com.zangar.beauty.partner.application.SpecialistInviteService;
import com.zangar.beauty.partner.application.SpecialistUpdate;
import com.zangar.beauty.partner.application.SpecialistWrite;
import com.zangar.beauty.partner.domain.InviteView;
import com.zangar.beauty.partner.domain.SpecialistView;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
@Routed(Routed.By.MEMBER)
public class BusinessSpecialistController {
    private final BusinessSpecialistService specialists;
    private final SpecialistInviteService invites;

    public BusinessSpecialistController(BusinessSpecialistService specialists, SpecialistInviteService invites) {
        this.specialists = specialists;
        this.invites = invites;
    }

    @PostMapping("/api/v1/partner/specialists/{id}/invite")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<InviteView> invite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        return ResponseEntity.status(HttpStatus.CREATED).body(invites.invite(jwt, id));
    }

    @DeleteMapping("/api/v1/partner/specialists/{id}/invite")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> revokeInvite(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        invites.revoke(jwt, id);
        return ResponseEntity.noContent().build();
    }

    @DeleteMapping("/api/v1/partner/specialists/{id}/account")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> unlinkAccount(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        invites.unlink(jwt, id);
        return ResponseEntity.noContent().build();
    }

    @GetMapping("/api/v1/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<SpecialistView> specialists(@AuthenticationPrincipal Jwt jwt) {
        return specialists.specialists(jwt);
    }

    @PostMapping("/api/v1/partner/specialists")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<SpecialistView> createSpecialist(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody SpecialistWrite body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(specialists.create(jwt, body));
    }

    @PutMapping("/api/v1/partner/specialists/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    SpecialistView updateSpecialist(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody SpecialistUpdate body) {
        return specialists.update(jwt, id, body);
    }

    @PutMapping("/api/v1/partner/specialists/{id}/availability")
    @PreAuthorize("hasAuthority('ROLE_business')")
    ResponseEntity<Void> specialistAvailability(
            @AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody AvailabilityWrite body) {
        specialists.setAvailability(jwt, id, body);
        return ResponseEntity.noContent().build();
    }
}
