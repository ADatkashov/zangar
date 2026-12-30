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
        // A block whose expiry passed but that the expiry job has not removed yet must not swallow the new one.
        if (ledger.overdue(SubjectType.CLIENT, subject)) blocks.delete(subject);
        String clean = terms.reason();
        int inserted = blocks.insert(subject, clean, actor.getSubject());
        if (inserted == 1) {
            audit.record(actor, role(actor), "client.blocked", "client", subject, Map.of("blocked", false), Map.of("blocked", true), clean);
            ledger.open(SubjectType.CLIENT, subject, terms, actor.getSubject(), RestrictionLedger.OPERATOR);
            report(SecurityEvents.Type.CLIENT_BLOCKED, "client.block", subject);
        }
        return blocks.find(subject);
    }

    /** Idempotent: unblocking a client that is not blocked changes nothing and writes no audit row. */
    @Transactional
    public void unblock(Jwt actor, String subject, String reason) {
        int removed = blocks.delete(subject);
        if (removed == 1) {
            audit.record(actor, role(actor), "client.unblocked", "client", subject, Map.of("blocked", true), Map.of("blocked", false), reason);
            ledger.close(SubjectType.CLIENT, subject, RestrictionLedger.OPERATOR, actor.getSubject(), reason);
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
