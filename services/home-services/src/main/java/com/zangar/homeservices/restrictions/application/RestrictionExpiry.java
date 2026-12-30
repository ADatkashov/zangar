package com.zangar.homeservices.restrictions.application;

import com.zangar.homeservices.restrictions.infrastructure.RestrictionRepository;
import com.zangar.homeservices.shared.EveryShard;
import com.zangar.homeservices.shared.SecurityEvents;
import java.util.List;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

/** Ends restrictions whose expiry has passed, together with their enforcement. */
// Disabled in the one-shot migrate profile, like the other sweepers.
@Component
@ConditionalOnProperty(name = "zangar.restrictions.expiry-enabled", havingValue = "true", matchIfMissing = true)
public class RestrictionExpiry {
    private final RestrictionRepository repo;
    private final List<RestrictedSubjects> subjects;
    private final SecurityEvents security;

    RestrictionExpiry(RestrictionRepository repo, List<RestrictedSubjects> subjects, SecurityEvents security) {
        this.repo = repo;
        this.subjects = subjects;
        this.security = security;
    }

    @EveryShard
    @Scheduled(initialDelayString = "${zangar.restrictions.expiry-initial-ms:20000}",
            fixedDelayString = "${zangar.restrictions.expiry-ms:30000}")
    @Transactional
    public void sweep() {
        for (var due : repo.lockOverdue(200)) {
            SubjectType type = SubjectType.of(due.subjectType());
            if (!subjects.stream().filter(s -> s.type() == type).findFirst().orElseThrow().release(due.subjectId())) continue;
            repo.end(type.code(), due.subjectId(), "expired", "system", null);
            var released = type == SubjectType.CLIENT ? SecurityEvents.Type.CLIENT_UNBLOCKED : SecurityEvents.Type.SPECIALIST_UNRESTRICTED;
            security.record(new SecurityEvents.Event(released, "system", "restriction.expired", type.code(), due.subjectId(), null, null));
        }
    }
}
