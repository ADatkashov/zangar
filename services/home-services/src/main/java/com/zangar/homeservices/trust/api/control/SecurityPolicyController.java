package com.zangar.homeservices.trust.api.control;

import com.zangar.homeservices.trust.application.PolicyDtos.*;
import com.zangar.homeservices.trust.application.SecurityPolicyService;
import jakarta.validation.Valid;
import java.util.List;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Versioned security policies. */
@RestController
@RequestMapping("/api/v1/control/security/policies")
class SecurityPolicyController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_READ')";
    private static final String MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_MANAGE')";

    private final SecurityPolicyService policies;

    SecurityPolicyController(SecurityPolicyService policies) {
        this.policies = policies;
    }

    @GetMapping
    @PreAuthorize(READ)
    List<PolicySummary> summaries() {
        return policies.summaries();
    }

    @GetMapping("/{key}")
    @PreAuthorize(READ)
    PolicyDetail detail(@PathVariable String key) {
        return policies.detail(key);
    }

    @PostMapping("/{key}/versions")
    @PreAuthorize(MANAGE)
    PolicyDetail draft(@AuthenticationPrincipal Jwt jwt, @PathVariable String key, @Valid @RequestBody DraftPolicy body) {
        return policies.draft(jwt, key, body);
    }

    @PostMapping("/{key}/versions/{version}/decision")
    @PreAuthorize(MANAGE)
    PolicyDetail decide(@AuthenticationPrincipal Jwt jwt, @PathVariable String key, @PathVariable int version,
                        @Valid @RequestBody DecidePolicy body) {
        return policies.decide(jwt, key, version, body);
    }
}
