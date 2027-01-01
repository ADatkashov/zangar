package com.zangar.beauty.clients.application;

import com.zangar.beauty.clients.domain.ClientBlock;
import com.zangar.beauty.clients.infrastructure.ClientBlockRepository;
import com.zangar.beauty.operators.application.ControlAuditLog;
import com.zangar.beauty.operators.application.OperatorDirectory;
import com.zangar.beauty.web.ApiException;
import com.zangar.beauty.web.PageQuery;
import com.zangar.beauty.web.PageResult;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;

/** Block and unblock of a client (ADR-017): a mandatory reason, audited, idempotent. */
@Service
public class ClientBlockService {
    private final ClientBlockRepository blocks;
    private final OperatorDirectory operators;
    private final ControlAuditLog audit;

    ClientBlockService(ClientBlockRepository blocks, OperatorDirectory operators, ControlAuditLog audit) {
        this.blocks = blocks;
        this.operators = operators;
        this.audit = audit;
    }

    public boolean isBlocked(String subject) {
        return blocks.isBlocked(subject);
    }

    /** The reason is deliberately not returned to the blocked person; support explains it. */
    public void requireNotBlocked(String subject) {
        if (isBlocked(subject)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_blocked",
                    "Booking is not available for this account. Contact support.");
        }
    }

    @Transactional
    public ClientBlock block(Jwt actor, String subject, String reason) {
        if (!blocks.isKnownClient(subject)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
        }
        if (operators.roleOf(subject).isPresent()) {
            throw new ApiException(HttpStatus.CONFLICT, "operator_subject", "An operator account cannot be blocked as a client");
        }
        if (blocks.insert(subject, reason.strip(), actor.getSubject()) == 1) {
            // No free text in the audit log: it cannot be erased. The block row holds the reason.
            audit.record(actor, "client.blocked", "client", subject, Map.of("blocked", false), Map.of("blocked", true), null);
        }
        return blocks.find(subject);
    }

    /** Idempotent: unblocking a client that is not blocked writes no audit row. */
    @Transactional
    public void unblock(Jwt actor, String subject, String reason) {
        if (blocks.delete(subject) == 1) {
            audit.record(actor, "client.unblocked", "client", subject, Map.of("blocked", true),
                    Map.of("blocked", false), reason);
        }
    }

    @Transactional(readOnly = true)
    public PageResult<ClientBlock> list(PageQuery page) {
        return page.result(blocks.count(), blocks.page(page.size(), page.offset()));
    }
}
