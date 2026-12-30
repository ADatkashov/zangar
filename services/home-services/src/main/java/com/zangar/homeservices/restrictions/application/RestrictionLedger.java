package com.zangar.homeservices.restrictions.application;

import com.zangar.homeservices.restrictions.application.RestrictionDtos.Terms;
import com.zangar.homeservices.restrictions.infrastructure.RestrictionRepository;
import java.util.UUID;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/** The record of a restriction, written in the transaction that changes the enforcement state. */
@Component
public class RestrictionLedger {
    public static final String OPERATOR = "operator";
    public static final String CONNECTION_REQUEST = "connection_request";
    public static final String APPROVAL = "approval";

    private final RestrictionRepository repo;

    RestrictionLedger(RestrictionRepository repo) {
        this.repo = repo;
    }

    /** True when a restriction is in force whose expiry has passed but that the expiry job has not ended yet. */
    public boolean overdue(SubjectType type, String subjectId) {
        return repo.overdue(type.code(), subjectId);
    }

    @Transactional(propagation = Propagation.MANDATORY)
    public void open(SubjectType type, String subjectId, Terms terms, String actor, String source) {
        repo.endOverdue(type.code(), subjectId);
        repo.insert(UUID.randomUUID(), type.code(), subjectId, terms, actor, source);
    }

    /** Ends the restriction in force, if there is a record of one. */
    @Transactional(propagation = Propagation.MANDATORY)
    public void close(SubjectType type, String subjectId, String kind, String actor, String reason) {
        repo.end(type.code(), subjectId, kind, actor, reason == null || reason.isBlank() ? null : reason.strip());
    }
}
