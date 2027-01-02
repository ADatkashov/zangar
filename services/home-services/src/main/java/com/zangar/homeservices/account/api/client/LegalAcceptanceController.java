package com.zangar.homeservices.account.api.client;

import com.zangar.homeservices.account.application.LegalAcceptanceService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** The signed-in user reads the current versions of the terms and privacy policy and records an acceptance. */
@RestController
@RequestMapping("/api/v1/me/legal")
class LegalAcceptanceController {
    private final LegalAcceptanceService service;

    LegalAcceptanceController(LegalAcceptanceService service) { this.service = service; }

    record AcceptInput(@NotNull @Pattern(regexp = "terms|privacy") String document,
                       @NotNull @Pattern(regexp = "[A-Za-z0-9._-]{1,40}") String version) {}

    @GetMapping
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    LegalAcceptanceService.Status status(@AuthenticationPrincipal Jwt jwt) { return service.status(jwt.getSubject()); }

    @PostMapping("/acceptances")
    @PreAuthorize("hasAuthority('ROLE_consumer')")
    LegalAcceptanceService.Status accept(@AuthenticationPrincipal Jwt jwt, @Valid @RequestBody AcceptInput in) {
        return service.accept(jwt.getSubject(), in.document(), in.version());
    }
}
