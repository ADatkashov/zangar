package com.zangar.homeservices.shared;

import com.zangar.homeservices.web.ControlAudit;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Component;

/** Injectable form of {@link ControlAudit} for use cases, which do not touch persistence themselves. Joins the caller's transaction. */
@Component
public class ControlEventLog {
    private final JdbcClient jdbc;

    ControlEventLog(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void record(Jwt actor, String action, Object resource) {
        ControlAudit.record(jdbc, actor, action, resource);
    }
}
