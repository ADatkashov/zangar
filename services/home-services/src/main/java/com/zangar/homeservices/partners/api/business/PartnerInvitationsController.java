package com.zangar.homeservices.partners.api.business;

import com.zangar.homeservices.partners.application.PartnerDtos.InviteView;
import com.zangar.homeservices.partners.application.PartnerInvitationService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Invitations into the caller's business (ADR 015); acceptance by the invited applicant. */
@RestController
@RequestMapping("/api/v1")
class PartnerInvitationsController {
    private final PartnerInvitationService service;

    PartnerInvitationsController(PartnerInvitationService service) {
        this.service = service;
    }

    record Invite(@NotBlank @Pattern(regexp = "\\+[1-9][0-9]{7,14}") String phone, @NotBlank String role) {}

    @PostMapping("/partner/invitations")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<InviteView> create(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody Invite body) {
        return ResponseEntity.status(HttpStatus.CREATED).body(service.create(jwt.getSubject(), body.phone(), body.role()));
    }

    @GetMapping("/partner/invitations")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<InviteView> pending(@AuthenticationPrincipal Jwt jwt) {
        return service.pending(jwt.getSubject());
    }

    @DeleteMapping("/partner/invitations/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @Transactional
    ResponseEntity<Void> revoke(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id) {
        service.revoke(jwt.getSubject(), id);
        return ResponseEntity.noContent().build();
    }

    /** Called by the Business app after sign-in: claims the invitation waiting for the caller's verified phone. */
    @PostMapping("/business-onboarding/invitation/accept")
    @PreAuthorize("hasAuthority('ROLE_business_applicant')")
    @Transactional
    Map<String, String> accept(@AuthenticationPrincipal Jwt jwt) {
        return Map.of("role", service.accept(jwt.getSubject()));
    }
}
