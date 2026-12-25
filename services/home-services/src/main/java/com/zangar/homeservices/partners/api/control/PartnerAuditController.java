package com.zangar.homeservices.partners.api.control;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

/** Read-only Control view of a business's membership changes (ADR 015). */
@RestController
@RequestMapping("/api/v1")
class PartnerAuditController {
    private final JdbcClient db;
    PartnerAuditController(JdbcClient db) { this.db = db; }

    record Entry(long id, String actor, String action, String target, String role, OffsetDateTime occurredAt) {}

    @GetMapping("/control/partners/{id}/member-audit")
    @PreAuthorize("hasAuthority('ROLE_control')")
    List<Entry> audit(@PathVariable UUID id, @RequestParam(defaultValue = "100") int limit) {
        int n = Math.max(1, Math.min(limit, 500));
        return db.sql("SELECT id, actor, action, target, role, occurred_at FROM partner_member_audit WHERE partner_id = :p "
                        + "ORDER BY id DESC LIMIT :n").param("p", id).param("n", n)
                .query((rs, i) -> new Entry(rs.getLong("id"), rs.getString("actor"), rs.getString("action"), rs.getString("target"),
                        rs.getString("role"), rs.getObject("occurred_at", OffsetDateTime.class))).list();
    }
}
