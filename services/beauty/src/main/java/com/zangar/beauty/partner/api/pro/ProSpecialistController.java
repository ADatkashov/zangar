package com.zangar.beauty.partner.api.pro;

import com.zangar.beauty.partner.application.AvailabilityWrite;
import com.zangar.beauty.partner.application.InviteAccept;
import com.zangar.beauty.partner.application.ProSpecialistService;
import com.zangar.beauty.partner.application.SpecialistLinkService;
import com.zangar.beauty.partner.domain.InviteAcceptance;
import com.zangar.beauty.partner.domain.MeView;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

@RestController
public class ProSpecialistController {
    private final ProSpecialistService specialists;

    private final SpecialistLinkService links;

    public ProSpecialistController(ProSpecialistService specialists, SpecialistLinkService links) {
        this.specialists = specialists;
        this.links = links;
    }

    @PostMapping("/api/v1/pro/invite/accept")
    @PreAuthorize("hasAnyAuthority('ROLE_consumer','ROLE_pro')")
    InviteAcceptance acceptInvite(@AuthenticationPrincipal Jwt jwt, Authentication authentication,
                                  @Valid @RequestBody InviteAccept body) {
        boolean holdsProRole = authentication.getAuthorities().stream().anyMatch(a -> a.getAuthority().equals("ROLE_pro"));
        return links.accept(jwt, body, holdsProRole);
    }

    @GetMapping("/api/v1/pro/me")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    MeView me(@AuthenticationPrincipal Jwt jwt) {
        return specialists.me(jwt);
    }

    @PutMapping("/api/v1/pro/availability")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    ResponseEntity<Void> availability(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AvailabilityWrite body) {
        specialists.setAvailability(jwt, body);
        return ResponseEntity.noContent().build();
    }
}
