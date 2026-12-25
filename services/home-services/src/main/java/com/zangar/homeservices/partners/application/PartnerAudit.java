package com.zangar.homeservices.partners.application;

import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;

/** ADR 015 membership audit: one row per role change / invitation event, written in the caller's transaction. */
public final class PartnerAudit {
    private PartnerAudit() {}

    public static void record(JdbcClient db, UUID partner, String actor, String action, String target, String role) {
        db.sql("INSERT INTO partner_member_audit(partner_id, actor, action, target, role) VALUES (:p, :a, :ac, :t, :r)")
                .param("p", partner).param("a", actor).param("ac", action).param("t", target).param("r", role).update();
    }
}
