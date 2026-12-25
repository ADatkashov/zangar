package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.clients.infrastructure.ClientBlockRepository;
import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Service-side client block (ADR-017). Enforced where orders are created; Keycloak is never touched. */
@Component
public class ClientBlocks {
    private final ClientBlockRepository blocks;

    ClientBlocks(ClientBlockRepository blocks) { this.blocks = blocks; }

    public boolean isBlocked(String subject) {
        return blocks.isBlocked(subject);
    }

    /** The reason is deliberately not returned to the blocked person; support explains it. */
    public void requireNotBlocked(String subject) {
        if (isBlocked(subject)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_blocked", "Ordering is not available for this account. Contact support.");
        }
    }
}
