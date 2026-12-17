package com.zangar.homeservices.web;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;

/** Written through the caller's transaction. Never store JWTs or request bodies. */
public final class ControlAudit {
    private ControlAudit() {}

    public static void record(JdbcClient jdbc, Jwt actor, String action, Object resource) {
        jdbc.sql("""
                INSERT INTO control_configuration_event (actor_subject, action, resource_id)
                VALUES (:actor, :action, :resource)
                """).param("actor", actor.getSubject()).param("action", action)
                .param("resource", resource.toString()).update();
    }
}
