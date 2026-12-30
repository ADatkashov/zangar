package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository;
import java.time.Clock;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Records approvals that have passed their date and removes the badge they carried. */
@Service
public class VerificationExpiry {
    private final VerificationRepository requests;
    private final VerificationBadge badge;
    private final SecurityEvents events;
    private final Clock clock;

    VerificationExpiry(VerificationRepository requests, VerificationBadge badge, SecurityEvents events, Clock clock) {
        this.requests = requests;
        this.badge = badge;
        this.events = events;
        this.clock = clock;
    }

    @Transactional
    public int expireDue() {
        var due = requests.due(clock.instant());
        due.forEach(this::expire);
        return due.size();
    }

    private void expire(Request request) {
        requests.transition(request.id(), "EXPIRED", null, null);
        requests.event(request.id(), "EXPIRED", null, "system", "system");
        badge.expired(request);
        events.record(new SecurityEvents.Event(SecurityEvents.Type.VERIFICATION_EXPIRED, "system", "verification.expiry",
                "verification", request.id().toString(), null, request.subjectId()));
    }
}
