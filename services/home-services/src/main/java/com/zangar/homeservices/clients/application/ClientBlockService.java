package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.clients.application.ClientDtos.Block;
import com.zangar.homeservices.clients.infrastructure.ClientBlockRepository;
import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorRole;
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

    public ClientBlockService(ClientBlockRepository blocks, OperatorDirectory operators, ControlAuditLog audit) {
        this.blocks = blocks;
        this.operators = operators;
        this.audit = audit;
    }

    @Transactional
    public Block block(Jwt actor, String subject, String reason) {
        boolean known = blocks.isKnownClient(subject);
        if (!known) throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
        boolean operator = operators.isBootstrap(subject)
                || blocks.hasOperatorRow(subject);
        if (operator) throw new ApiException(HttpStatus.CONFLICT, "operator_subject", "An operator account cannot be blocked as a client");
        String clean = reason.strip();
        int inserted = blocks.insert(subject, clean, actor.getSubject());
        if (inserted == 1) {
            audit.record(actor, role(actor), "client.blocked", "client", subject, Map.of("blocked", false), Map.of("blocked", true), clean);
        }
        return blocks.find(subject);
    }

    /** Idempotent: unblocking a client that is not blocked changes nothing and writes no audit row. */
    @Transactional
    public void unblock(Jwt actor, String subject, String reason) {
        int removed = blocks.delete(subject);
        if (removed == 1) {
            audit.record(actor, role(actor), "client.unblocked", "client", subject, Map.of("blocked", true), Map.of("blocked", false), reason);
        }
    }

    private OperatorRole role(Jwt actor) {
        return operators.roleOf(actor.getSubject()).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }
}
