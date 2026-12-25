package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Service-side client block (ADR-017). Enforced where orders are created; Keycloak is never touched. */
@Component
public class ClientBlocks {
    private final JdbcClient db;

    ClientBlocks(JdbcClient db) { this.db = db; }

    public boolean isBlocked(String subject) {
        return db.sql("SELECT EXISTS (SELECT 1 FROM control_client_block WHERE subject = :s)").param("s", subject).query(Boolean.class).single();
    }

    /** The reason is deliberately not returned to the blocked person; support explains it. */
    public void requireNotBlocked(String subject) {
        if (isBlocked(subject)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_blocked", "Ordering is not available for this account. Contact support.");
        }
    }
}
