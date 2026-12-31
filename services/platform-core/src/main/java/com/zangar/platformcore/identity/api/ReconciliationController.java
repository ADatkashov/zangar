package com.zangar.platformcore.identity.api;

import com.zangar.platformcore.identity.application.Reconciliation;
import com.zangar.platformcore.identity.domain.Fields;
import com.zangar.platformcore.security.ServiceClients;
import com.zangar.platformcore.web.ApiException;
import java.util.List;
import java.util.function.Function;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

/** Reconciliation for domain services. A caller sees only its own domain's records. */
@RestController
@RequestMapping("/internal/v1/identity/reconciliation")
@ConditionalOnProperty(name = "zangar.core.identity.enabled", havingValue = "true")
public class ReconciliationController {
    private static final java.util.Set<String> DOMAINS = java.util.Set.of("home", "beauty");
    private final Reconciliation reconciliation;
    private final ServiceClients clients;

    ReconciliationController(Reconciliation reconciliation, ServiceClients clients) {
        this.reconciliation = reconciliation;
        this.clients = clients;
    }

    public record ChoicePage(List<Reconciliation.Held> choices) { }

    @PostMapping("/records")
    Reconciliation.RecordDiff records(@AuthenticationPrincipal Jwt token,
            @RequestBody Reconciliation.RecordPage page) {
        return as(token, domain -> reconciliation.records(domain, page));
    }

    @PostMapping("/choices")
    Reconciliation.ChoiceDiff choices(@AuthenticationPrincipal Jwt token, @RequestBody ChoicePage page) {
        return as(token, domain -> reconciliation.choices(page.choices()));
    }

    private <T> T as(Jwt token, Function<String, T> work) {
        String domain = clients.domainOf(token).filter(DOMAINS::contains).orElseThrow(
                () -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
        try {
            return work.apply(domain);
        } catch (Fields.Invalid e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Request validation failed");
        }
    }
}
