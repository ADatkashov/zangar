package com.zangar.homeservices.trust.application;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.infrastructure.SecurityEventRepository;
import com.zangar.homeservices.web.CorrelationIdFilter;
import java.time.Clock;
import java.util.List;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.TransactionDefinition;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Writes security events in a savepoint of the caller's transaction (or a transaction of its own), so a failed insert
 * never breaks the business request. Events a caller can provoke are written once per actor, type and minute.
 */
@Component
class SecurityEventRecorder implements SecurityEvents {
    private static final Logger log = LoggerFactory.getLogger(SecurityEventRecorder.class);
    private static final List<String> ROLES = List.of("control", "business", "pro", "consumer");
    private static final int REMEMBERED = 10_000;

    private final SecurityEventRepository events;
    private final ObjectProvider<CentralAudit> central;
    private final Clock clock;
    private final TransactionTemplate savepoint;
    /** Spares the database during a flood; the unique dedupe key is what actually bounds the rows. */
    private final java.util.Set<String> seen = new java.util.HashSet<>();
    private long seenMinute;

    SecurityEventRecorder(SecurityEventRepository events, Clock clock, PlatformTransactionManager transactions,
                          ObjectProvider<CentralAudit> central) {
        this.events = events;
        this.central = central;
        this.clock = clock;
        this.savepoint = new TransactionTemplate(transactions);
        this.savepoint.setPropagationBehavior(TransactionDefinition.PROPAGATION_NESTED);
    }

    @Override
    public void record(Event event) {
        try {
            Authentication auth = SecurityContextHolder.getContext().getAuthentication();
            Jwt jwt = auth != null && auth.getPrincipal() instanceof Jwt token ? token : null;
            String actor = event.actor() != null ? event.actor() : jwt == null ? null : jwt.getSubject();
            if (actor == null || actor.isBlank()) return;
            String role = event.actor() != null ? "system" : role(auth);
            String dedupe = null;
            if (event.type().bounded()) {
                long minute = clock.millis() / 60_000L;
                dedupe = event.type().name() + "|" + actor + "|" + minute;
                if (!firstThisMinute(dedupe, minute)) return;
            }
            var row = new SecurityEventRepository.Row(event, actor, role, MDC.get(CorrelationIdFilter.MDC_KEY), dedupe);
            savepoint.executeWithoutResult(tx -> events.insert(row).ifPresent(stored -> forward(row, stored)));
        } catch (RuntimeException e) {
            log.warn("security event not recorded: {} {}", event.type(), e.getClass().getSimpleName());
        }
    }

    @Override
    public void subjectErased(String subject) {
        central.ifAvailable(audit -> audit.subjectErased(subject));
    }

    /** In a savepoint of its own: the local record never depends on the central one. */
    private void forward(SecurityEventRepository.Row row, SecurityEventRepository.Stored stored) {
        central.ifAvailable(audit -> {
            try {
                savepoint.executeWithoutResult(tx -> audit.forward(row, stored));
            } catch (RuntimeException e) {
                audit.notForwarded();
                log.warn("security event not queued for the central audit: {} {}", row.event().type(),
                        e.getClass().getSimpleName());
            }
        });
    }

    private synchronized boolean firstThisMinute(String key, long minute) {
        if (minute != seenMinute || seen.size() >= REMEMBERED) {
            seen.clear();
            seenMinute = minute;
        }
        return seen.add(key);
    }

    private static String role(Authentication auth) {
        var granted = auth.getAuthorities().stream().map(a -> a.getAuthority()).toList();
        return ROLES.stream().filter(r -> granted.contains("ROLE_" + r)).findFirst().orElse("unknown");
    }
}
