package com.zangar.homeservices.restrictions.application;

import com.zangar.homeservices.restrictions.application.RestrictionDtos.Terms;
import com.zangar.homeservices.restrictions.infrastructure.RestrictionRepository;
import com.zangar.homeservices.web.ApiException;
import java.time.temporal.ChronoUnit;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** The record of a restriction, written in the transaction that changes the enforcement state. */
@Component
public class RestrictionLedger {
    public static final String OPERATOR = "operator";
    public static final String CONNECTION_REQUEST = "connection_request";

    private final RestrictionRepository repo;

    RestrictionLedger(RestrictionRepository repo) {
        this.repo = repo;
    }

    /** The record written when a lift carries no reason (installed Control builds do not send one). */
    public static final String NOT_GIVEN = "not_given";

    /**
     * Locks the record in force, if any. Every change takes it before the enforcement row, which is also the order of
     * expiry and appeal decisions.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void lock(SubjectType type, String subjectId) {
        repo.lockActive(type.code(), subjectId);
    }

    /** True when a restriction is in force whose expiry has passed but that the expiry job has not ended yet. */
    public boolean overdue(SubjectType type, String subjectId) {
        return repo.overdue(type.code(), subjectId);
    }

    /**
     * Records a restriction that has just been put in force. A record still open at this point is stale (an instance
     * without the ledger lifted the enforcement) and is ended first.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public UUID open(SubjectType type, String subjectId, Terms terms, String actor, String source) {
        repo.endOverdue(type.code(), subjectId);
        repo.end(type.code(), subjectId, "superseded", "system", null);
        UUID id = UUID.randomUUID();
        repo.insert(id, type.code(), subjectId, terms, actor, source);
        return id;
    }

    /**
     * A restriction repeated while already in force: records it if the record is missing; a different explanation or
     * expiry is refused rather than silently dropped.
     */
    @Transactional(propagation = Propagation.MANDATORY)
    public void repeat(SubjectType type, String subjectId, Terms terms, String actor) {
        var active = repo.active(type.code(), subjectId);
        if (active.isEmpty()) {
            open(type, subjectId, terms, actor, OPERATOR);
            return;
        }
        boolean otherNote = terms.partyNote() != null && !terms.partyNote().equals(active.get().partyNote());
        boolean otherExpiry = terms.expiresAt() != null && (active.get().expiresAt() == null
                || !terms.expiresAt().toInstant().truncatedTo(ChronoUnit.MILLIS)
                        .equals(active.get().expiresAt().toInstant().truncatedTo(ChronoUnit.MILLIS)));
        if (otherNote || otherExpiry) {
            throw new ApiException(HttpStatus.CONFLICT, "already_restricted",
                    "A restriction is in force; lift it before setting other terms");
        }
    }

    /** Ends the record in force, if there is one, and returns its id. */
    @Transactional(propagation = Propagation.MANDATORY)
    public Optional<UUID> close(SubjectType type, String subjectId, String kind, String actor, String reason) {
        String clean = reason == null || reason.isBlank() ? null : reason.strip();
        if (clean == null && OPERATOR.equals(kind)) clean = NOT_GIVEN;
        return repo.end(type.code(), subjectId, kind, actor, clean);
    }
}
