package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.account.domain.PersonalDataErasure;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.verification.application.VerificationModels.Request;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository;
import java.time.Clock;
import java.util.Set;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * The verification part of an account deletion: the person's documents do not outlive the account. Their specialist
 * requests and company drafts are cancelled, stripped of files and personal fields; company requests already submitted are
 * the company's records and only lose the reference to the person. Can be repeated.
 */
@Service
public class VerificationErasure implements PersonalDataErasure {
    private static final Set<String> OPEN = Set.of("DRAFT", "SUBMITTED", "IN_REVIEW", "APPROVED", "EXPIRED");

    private final VerificationRepository requests;
    private final VerificationBadge badge;
    private final PhotoStorage storage;
    private final Clock clock;

    VerificationErasure(VerificationRepository requests, VerificationBadge badge, PhotoStorage storage, Clock clock) {
        this.requests = requests;
        this.badge = badge;
        this.storage = storage;
        this.clock = clock;
    }

    @Override
    @Transactional(propagation = Propagation.MANDATORY)
    public void erase(String subject) {
        for (Request request : requests.erasable(subject, clock.instant())) {
            requests.documentKeys(request.id()).forEach(storage::deletePhoto); // a storage failure aborts the deletion
            if (OPEN.contains(request.status())) {
                if (Set.of("APPROVED", "EXPIRED").contains(request.status())) badge.expired(request);
                requests.transition(request.id(), "CANCELLED", null, null);
                requests.event(request.id(), "CANCELLED", null, "erased", "system");
            }
            requests.erase(request.id());
        }
        requests.forgetActor(subject);
    }
}
