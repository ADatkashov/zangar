package com.zangar.homeservices.partners.api.business;

import org.springframework.http.HttpStatus;
import com.zangar.homeservices.partners.application.PartnerDtos.Member;
import com.zangar.homeservices.partners.application.PartnerMembersService;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The caller's role and permissions, the member list and role changes inside one business (ADR 015). */
@RestController
@RequestMapping("/api/v1/partner")
class PartnerMembersController {
    private final PartnerMembersService service;

    PartnerMembersController(PartnerMembersService service) {
        this.service = service;
    }

    /** What the caller may do; the app shows or hides actions from this, the server still enforces every call. */
    @GetMapping("/access")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Map<String, Object> access(@AuthenticationPrincipal Jwt jwt) {
        return service.access(jwt.getSubject());
    }

    @GetMapping("/members")
    @PreAuthorize("hasAuthority('ROLE_business')")
    List<Member> members(@AuthenticationPrincipal Jwt jwt) {
        return service.members(jwt.getSubject());
    }

    record RoleChange(String role) {}

    @PutMapping("/members/{id}/role")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Member changeRole(@AuthenticationPrincipal Jwt jwt, @PathVariable String id, @RequestBody RoleChange body) {
        return service.changeRole(jwt.getSubject(), id, body == null || body.role() == null ? "" : body.role());
    }

    @DeleteMapping("/members/{id}")
    @PreAuthorize("hasAuthority('ROLE_business')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void remove(@AuthenticationPrincipal Jwt jwt, @PathVariable String id) {
        service.remove(jwt.getSubject(), id);
    }

    record SpecialistLink(UUID specialistId) {}

    /** Links a member account to one of the business's own specialists (or unlinks with null). OWNER only. */
    @PutMapping("/members/{id}/specialist")
    @PreAuthorize("hasAuthority('ROLE_business')")
    Member linkSpecialist(@AuthenticationPrincipal Jwt jwt, @PathVariable String id, @RequestBody SpecialistLink body) {
        return service.linkSpecialist(jwt.getSubject(), id, body == null ? null : body.specialistId());
    }
}
