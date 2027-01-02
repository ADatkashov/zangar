package com.zangar.homeservices.catalog.application;

import com.zangar.homeservices.catalog.infrastructure.ControlCatalogMediaRepository;
import com.zangar.homeservices.restrictions.application.RestrictedSubjects;
import com.zangar.homeservices.restrictions.application.SubjectType;
import java.util.Optional;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Component;

/** The specialist restriction as seen by expiry, appeals and the restricted person. */
@Component
class SpecialistRestrictions implements RestrictedSubjects {
    private final ControlCatalogMediaRepository repo;
    private final ApplicationEventPublisher events;

    SpecialistRestrictions(ControlCatalogMediaRepository repo, ApplicationEventPublisher events) {
        this.repo = repo;
        this.events = events;
    }

    @Override
    public SubjectType type() { return SubjectType.SPECIALIST; }

    @Override
    public Optional<String> ownedBy(String account) { return repo.specialistOf(account).map(UUID::toString); }

    @Override
    public boolean release(String subjectId) {
        if (repo.release(UUID.fromString(subjectId)) == 0) return false;
        events.publishEvent(new StorefrontChanged());
        return true;
    }
}
