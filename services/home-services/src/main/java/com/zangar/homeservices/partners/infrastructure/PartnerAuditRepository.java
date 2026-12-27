package com.zangar.homeservices.partners.infrastructure;

import com.zangar.homeservices.partners.application.PartnerDtos.Entry;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** ADR 015 membership audit: one row per role change / invitation event, written in the caller's transaction. */
@Repository
public class PartnerAuditRepository {
    private final JdbcClient db;

    PartnerAuditRepository(JdbcClient db) {
        this.db = db;
    }

    public void record(UUID partner, String actor, String action, String target, String role) {
        db.sql("INSERT INTO partner_member_audit(partner_id, actor, action, target, role) VALUES (:p, :a, :ac, :t, :r)")
                .param("p", partner).param("a", actor).param("ac", action).param("t", target).param("r", role).update();
    }

    public List<Entry> entries(UUID id, int n) {
        return db.sql("SELECT id, actor, action, target, role, occurred_at FROM partner_member_audit WHERE partner_id = :p "
                        + "ORDER BY id DESC LIMIT :n").param("p", id).param("n", n)
                .query((rs, i) -> new Entry(rs.getLong("id"), rs.getString("actor"), rs.getString("action"), rs.getString("target"),
                        rs.getString("role"), rs.getObject("occurred_at", OffsetDateTime.class))).list();
    }
}
