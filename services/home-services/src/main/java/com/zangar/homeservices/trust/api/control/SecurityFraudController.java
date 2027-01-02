package com.zangar.homeservices.trust.api.control;

import com.zangar.homeservices.trust.application.FraudService;
import com.zangar.homeservices.trust.application.TrustDtos.*;
import com.zangar.homeservices.web.ControlPage;
import jakarta.validation.Valid;
import java.util.List;
import java.util.UUID;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.*;

/** Fraud cases and the monitor-only rules. */
@RestController
@RequestMapping("/api/v1/control/security")
class SecurityFraudController {
    private static final String READ = "hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_READ')";
    private static final String MANAGE = "hasAuthority('ROLE_control') and @operators.can(authentication, 'SECURITY_MANAGE')";

    private final FraudService fraud;

    SecurityFraudController(FraudService fraud) {
        this.fraud = fraud;
    }

    @GetMapping("/fraud-cases")
    @PreAuthorize(READ)
    ControlPage<CaseView> cases(@RequestParam(required = false) String status, @RequestParam(required = false) String rule,
                                @RequestParam(defaultValue = "50") int limit, @RequestParam(defaultValue = "0") int offset) {
        return fraud.cases(status, rule, limit, offset);
    }

    @GetMapping("/fraud-cases/{id}")
    @PreAuthorize(READ)
    CaseDetail detail(@PathVariable UUID id) {
        return fraud.detail(id);
    }

    @PostMapping("/fraud-cases/{id}/decision")
    @PreAuthorize(MANAGE)
    CaseDetail decide(@AuthenticationPrincipal Jwt jwt, @PathVariable UUID id, @Valid @RequestBody DecideCase body) {
        return fraud.decide(jwt, id, body);
    }

    @GetMapping("/rules")
    @PreAuthorize(READ)
    List<RuleView> rules() {
        return fraud.rules();
    }

    @GetMapping("/rules/{key}/history")
    @PreAuthorize(READ)
    List<RuleView> history(@PathVariable String key) {
        return fraud.history(key);
    }

    @PutMapping("/rules/{key}")
    @PreAuthorize(MANAGE)
    RuleView change(@AuthenticationPrincipal Jwt jwt, @PathVariable String key, @Valid @RequestBody ChangeRule body) {
        return fraud.change(jwt, key, body);
    }
}
