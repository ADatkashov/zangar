package com.zangar.reference.web;

import java.util.Map;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Reference endpoints demonstrating authenticated and role-protected resources. Replace in real services. */
@RestController
@RequestMapping("/api/v1")
public class ReferenceController {
    @GetMapping("/whoami")
    Map<String, String> whoami(@AuthenticationPrincipal Jwt jwt) {
        return Map.of("subject", jwt.getSubject());
    }

    @GetMapping("/admin/ping")
    @PreAuthorize("hasAuthority('ROLE_control')")
    Map<String, String> adminPing() {
        return Map.of("status", "ok");
    }
}
