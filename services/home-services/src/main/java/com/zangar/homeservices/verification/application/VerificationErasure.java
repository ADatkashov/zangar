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
 * The verification part of an account deletion that the deletion flow completes. It never completes for a person linked to
 * a specialist, company or operator record, so their documents are not reached. Files the person added to specialist
 * requests and company drafts are removed, and a request left without documents is cancelled and anonymised; submitted
 * company requests are the company's records and only lose the reference to the person. Can be repeated.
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
        for (var row : requests.erasable(subject, clock.instant())) {
            Request request = row.view();
            requests.uploadedBy(request.id(), subject).forEach(d -> {
                storage.deletePhoto(d.storageKey()); // a storage failure aborts the deletion
                requests.deleteDocument(d.id());
            });
            // A request this person only added to, or that holds someone else's documents, goes on without theirs.
            if (!subject.equals(row.submittedBy()) || !requests.stored(request.id()).isEmpty()) continue;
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
