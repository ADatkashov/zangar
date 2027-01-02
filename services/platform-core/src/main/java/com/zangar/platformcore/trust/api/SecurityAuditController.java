package com.zangar.platformcore.trust.api;

import com.zangar.platformcore.trust.application.AuditQuery;
import com.zangar.platformcore.trust.application.AuditReadService;
import java.time.Instant;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.ModelAttribute;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/** Read only: the audit has no write API. The security chain has already required the Control audience. */
@RestController
@RequestMapping("/api/v1/control/security/audit")
@ConditionalOnProperty(name = "zangar.core.trust.enabled", havingValue = "true")
public class SecurityAuditController {
    private final AuditReadService audit;

    SecurityAuditController(AuditReadService audit) {
        this.audit = audit;
    }

    public record Filter(String domain, String shard, String type, String severity, String result, String actor,
            String resourceType, String resourceId, UUID cityId,
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) Instant from,
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) Instant to, Long beforeId) {

        AuditQuery query() {
            return new AuditQuery(domain, shard, type, severity, result, actor, resourceType, resourceId, cityId,
                    from, to, beforeId);
        }
    }

    @GetMapping("/events")
    AuditReadService.Page events(@AuthenticationPrincipal Jwt token, @ModelAttribute Filter filter,
            @RequestParam(defaultValue = "50") int limit) {
        return audit.events(caller(token), filter.query(), limit);
    }

    @GetMapping("/summary")
    AuditReadService.Summary summary(@AuthenticationPrincipal Jwt token, @ModelAttribute Filter filter) {
        return audit.summary(caller(token), filter.query());
    }

    private static AuditReadService.Caller caller(Jwt token) {
        return new AuditReadService.Caller(token.getSubject(), token.getClaimAsStringList("roles"));
    }
}
