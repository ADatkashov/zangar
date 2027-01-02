package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.clients.infrastructure.ClientBlockRepository;
import com.zangar.homeservices.restrictions.application.RestrictedSubjects;
import com.zangar.homeservices.restrictions.application.SubjectType;
import java.util.Optional;
import org.springframework.stereotype.Component;

/** The client block as a restriction: the subject is the account itself. */
@Component
class ClientRestrictions implements RestrictedSubjects {
    private final ClientBlockRepository blocks;

    ClientRestrictions(ClientBlockRepository blocks) { this.blocks = blocks; }

    @Override
    public SubjectType type() { return SubjectType.CLIENT; }

    @Override
    public Optional<String> ownedBy(String account) { return Optional.of(account); }

    @Override
    public boolean release(String subjectId) {
        blocks.delete(subjectId);
        return true; // blocks and their records are both owned by the primary shard
    }
}
