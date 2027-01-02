package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.web.ControlAudit;
import java.time.OffsetDateTime;
import java.util.Optional;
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

    /** An action of the service itself, such as retention: the actor is a fixed {@code system:} name. */
    public void recordSystem(String actor, String action, Object resource) {
        jdbc.sql("INSERT INTO control_configuration_event (actor_subject, action, resource_id) VALUES (:actor, :action, :resource)")
                .param("actor", actor).param("action", action).param("resource", resource.toString()).update();
    }

    public long count(String actor, String action) {
        return jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE actor_subject = :actor AND action = :action")
                .param("actor", actor).param("action", action).query(Long.class).single();
    }

    public Optional<OffsetDateTime> last(String actor) {
        return jdbc.sql("SELECT created_at FROM control_configuration_event WHERE actor_subject = :actor ORDER BY id DESC LIMIT 1")
                .param("actor", actor).query((rs, n) -> rs.getObject(1, OffsetDateTime.class)).optional();
    }
}
