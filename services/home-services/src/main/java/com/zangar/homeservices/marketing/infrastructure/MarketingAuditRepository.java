package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.web.ControlAudit;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** Control audit trail of marketing changes; written through the caller's transaction. */
@Repository
public class MarketingAuditRepository {
    private final JdbcClient jdbc;

    MarketingAuditRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void record(Jwt actor, String action, Object resource) {
        ControlAudit.record(jdbc, actor, action, resource);
    }
}
