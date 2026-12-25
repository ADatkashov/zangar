package com.zangar.beauty.partner.api.pro;

import com.zangar.beauty.partner.application.AvailabilityWrite;
import com.zangar.beauty.partner.application.ProSpecialistService;
import com.zangar.beauty.partner.domain.MeView;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
public class ProSpecialistController {
    private final ProSpecialistService specialists;

    public ProSpecialistController(ProSpecialistService specialists) {
        this.specialists = specialists;
    }

    @GetMapping("/api/v1/pro/me")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional(readOnly = true)
    MeView me(@AuthenticationPrincipal Jwt jwt) {
        return specialists.me(jwt);
    }

    @PutMapping("/api/v1/pro/availability")
    @PreAuthorize("hasAuthority('ROLE_pro')")
    @Transactional
    ResponseEntity<Void> availability(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AvailabilityWrite body) {
        specialists.setAvailability(jwt, body);
        return ResponseEntity.noContent().build();
    }
}
