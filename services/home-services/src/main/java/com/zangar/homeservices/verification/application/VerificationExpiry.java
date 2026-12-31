package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository;
import java.time.Clock;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;

/** Records approvals that have passed their date and removes the badge they carried. */
@Service
public class VerificationExpiry {
    private final VerificationRepository requests;
    private final VerificationBadge badge;
    private final SecurityEvents events;
    private final Clock clock;

    private static final Logger log = LoggerFactory.getLogger(VerificationExpiry.class);

    private final TransactionTemplate transaction;

    VerificationExpiry(VerificationRepository requests, VerificationBadge badge, SecurityEvents events, Clock clock,
                       PlatformTransactionManager transactions) {
        this.requests = requests;
        this.badge = badge;
        this.events = events;
        this.clock = clock;
        this.transaction = new TransactionTemplate(transactions);
    }

    /** Each approval in its own transaction: one that cannot be written now is retried later and holds up no other. */
    public int expireDue() {
        int expired = 0;
        for (UUID id : requests.dueIds(clock.instant())) {
            try {
                if (lapse(id)) expired++;
            } catch (RuntimeException e) {
                log.warn("verification expiry failed, will retry: {}", e.getClass().getSimpleName());
            }
        }
        return expired;
    }

    /** Records one approval as expired if its date has passed; joins the caller's transaction when there is one. */
    public boolean lapse(UUID id) {
        return Boolean.TRUE.equals(transaction.execute(t -> requests.lockLapsed(id, clock.instant()).map(request -> {
            expire(request);
            return true;
        }).orElse(false)));
    }

    private void expire(Request request) {
        requests.transition(request.id(), "EXPIRED", null, null);
        requests.event(request.id(), "EXPIRED", null, "system", "system");
        badge.expired(request);
        events.record(new SecurityEvents.Event(SecurityEvents.Type.VERIFICATION_EXPIRED, "system", "verification.expiry",
                "verification", request.id().toString(), null, request.subjectId()));
    }
}
