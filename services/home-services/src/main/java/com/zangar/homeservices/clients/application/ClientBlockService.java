package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.clients.application.ClientDtos.Block;
import com.zangar.homeservices.clients.infrastructure.ClientBlockRepository;
import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.restrictions.application.RestrictionDtos;
import com.zangar.homeservices.restrictions.application.RestrictionLedger;
import com.zangar.homeservices.restrictions.application.SubjectType;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.web.ApiException;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Block / unblock (slot 014): a service-side flag with a mandatory reason, audited, idempotent (ADR-017). */
@Service
public class ClientBlockService {
    private final ClientBlockRepository blocks;
    private final OperatorDirectory operators;
    private final ControlAuditLog audit;

    private final RestrictionLedger ledger;
    private final SecurityEvents security;

    public ClientBlockService(ClientBlockRepository blocks, OperatorDirectory operators, ControlAuditLog audit,
                              RestrictionLedger ledger, SecurityEvents security) {
        this.ledger = ledger;
        this.security = security;
        this.blocks = blocks;
        this.operators = operators;
        this.audit = audit;
    }

    @Transactional
    public Block block(Jwt actor, String subject, RestrictionDtos.Terms terms) {
        boolean known = blocks.isKnownClient(subject);
        if (!known) throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
        boolean operator = operators.isBootstrap(subject)
                || blocks.hasOperatorRow(subject);
        if (operator) throw new ApiException(HttpStatus.CONFLICT, "operator_subject", "An operator account cannot be blocked as a client");
        ledger.lock(SubjectType.CLIENT, subject);
        // A block whose expiry passed but that the expiry job has not removed yet must not swallow the new one.
        if (ledger.overdue(SubjectType.CLIENT, subject)) blocks.delete(subject);
        if (blocks.insert(subject, terms.reason(), actor.getSubject()) == 1) {
            var record = ledger.open(SubjectType.CLIENT, subject, terms, actor.getSubject(), RestrictionLedger.OPERATOR);
            // No free text in the audit log: it cannot be erased. The restriction record holds the reason.
            audit.record(actor, role(actor), "client.blocked", "client", subject, Map.of("blocked", false),
                    Map.of("blocked", true, "restrictionId", record.toString()), null);
            report(SecurityEvents.Type.CLIENT_BLOCKED, "client.block", subject);
        } else {
            ledger.repeat(SubjectType.CLIENT, subject, terms, actor.getSubject());
        }
        return blocks.find(subject);
    }

    /**
     * Idempotent: unblocking a client that is not blocked writes no audit row; a record left open by an instance
     * without the ledger is still ended.
     */
    @Transactional
    public void unblock(Jwt actor, String subject, String reason) {
        ledger.lock(SubjectType.CLIENT, subject);
        int removed = blocks.delete(subject);
        var record = ledger.close(SubjectType.CLIENT, subject, RestrictionLedger.OPERATOR, actor.getSubject(), reason);
        if (removed == 1) {
            var after = new java.util.HashMap<String, Object>(Map.of("blocked", false));
            record.ifPresent(id -> after.put("restrictionId", id.toString()));
            audit.record(actor, role(actor), "client.unblocked", "client", subject, Map.of("blocked", true), after, null);
            report(SecurityEvents.Type.CLIENT_UNBLOCKED, "client.unblock", subject);
        }
    }

    private void report(SecurityEvents.Type type, String action, String subject) {
        security.record(SecurityEvents.Event.of(type, action, "client", subject));
    }

    private OperatorRole role(Jwt actor) {
        return operators.roleOf(actor.getSubject()).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }
}
