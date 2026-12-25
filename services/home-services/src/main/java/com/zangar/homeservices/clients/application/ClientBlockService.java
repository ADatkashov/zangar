package com.zangar.homeservices.clients.application;

import com.zangar.homeservices.clients.application.ClientDtos.Block;
import com.zangar.homeservices.operators.application.ControlAuditLog;
import com.zangar.homeservices.operators.application.OperatorDirectory;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.web.ApiException;
import java.util.Map;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Block / unblock (slot 014): a service-side flag with a mandatory reason, audited, idempotent (ADR-017). */
@Service
public class ClientBlockService {
    private final JdbcClient db;
    private final OperatorDirectory operators;
    private final ControlAuditLog audit;

    public ClientBlockService(JdbcClient db, OperatorDirectory operators, ControlAuditLog audit) {
        this.db = db;
        this.operators = operators;
        this.audit = audit;
    }

    @Transactional
    public Block block(Jwt actor, String subject, String reason) {
        boolean known = db.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE consumer_subject = :s) OR EXISTS (SELECT 1 FROM user_profile WHERE subject = :s)")
                .param("s", subject).query(Boolean.class).single();
        if (!known) throw new ApiException(HttpStatus.NOT_FOUND, "client_not_found", "No such client");
        boolean operator = operators.isBootstrap(subject)
                || db.sql("SELECT EXISTS (SELECT 1 FROM control_operator WHERE subject = :s)").param("s", subject).query(Boolean.class).single();
        if (operator) throw new ApiException(HttpStatus.CONFLICT, "operator_subject", "An operator account cannot be blocked as a client");
        String clean = reason.strip();
        int inserted = db.sql("INSERT INTO control_client_block (subject, reason, blocked_by) VALUES (:s, :r, :by) ON CONFLICT (subject) DO NOTHING")
                .param("s", subject).param("r", clean).param("by", actor.getSubject()).update();
        if (inserted == 1) {
            audit.record(actor, role(actor), "client.blocked", "client", subject, Map.of("blocked", false), Map.of("blocked", true), clean);
        }
        return db.sql("SELECT reason, blocked_at, blocked_by FROM control_client_block WHERE subject = :s").param("s", subject)
                .query((rs, i) -> new Block(rs.getString(1), ClientDirectoryService.iso(rs, 2), rs.getString(3))).single();
    }

    /** Idempotent: unblocking a client that is not blocked changes nothing and writes no audit row. */
    @Transactional
    public void unblock(Jwt actor, String subject, String reason) {
        int removed = db.sql("DELETE FROM control_client_block WHERE subject = :s").param("s", subject).update();
        if (removed == 1) {
            audit.record(actor, role(actor), "client.unblocked", "client", subject, Map.of("blocked", true), Map.of("blocked", false), reason);
        }
    }

    private OperatorRole role(Jwt actor) {
        return operators.roleOf(actor.getSubject()).orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "forbidden", "Access denied"));
    }
}
