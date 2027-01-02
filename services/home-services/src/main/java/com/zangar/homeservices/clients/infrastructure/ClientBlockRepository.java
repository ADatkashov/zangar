package com.zangar.homeservices.clients.infrastructure;

import com.zangar.homeservices.clients.application.ClientDtos.Block;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The control_client_block flag. */
@Repository
public class ClientBlockRepository {
    private final JdbcClient db;

    ClientBlockRepository(JdbcClient db) {
        this.db = db;
    }

    public boolean isBlocked(String subject) {
        return db.sql("""
                SELECT EXISTS (SELECT 1 FROM control_client_block WHERE subject = :s)
                  AND NOT EXISTS (SELECT 1 FROM account_restriction WHERE subject_type = 'client' AND subject_id = :s
                                  AND lifted_at IS NULL AND expires_at <= clock_timestamp())""")
                .param("s", subject).query(Boolean.class).single();
    }

    public boolean isKnownClient(String subject) {
        return db.sql("SELECT EXISTS (SELECT 1 FROM booking_request WHERE consumer_subject = :s) OR EXISTS (SELECT 1 FROM user_profile WHERE subject = :s)")
                .param("s", subject).query(Boolean.class).single();
    }

    public boolean hasOperatorRow(String subject) {
        return db.sql("SELECT EXISTS (SELECT 1 FROM control_operator WHERE subject = :s)").param("s", subject).query(Boolean.class).single();
    }

    /** Returns 0 when the client is already blocked. */
    public int insert(String subject, String reason, String blockedBy) {
        return db.sql("INSERT INTO control_client_block (subject, reason, blocked_by) VALUES (:s, :r, :by) ON CONFLICT (subject) DO NOTHING")
                .param("s", subject).param("r", reason).param("by", blockedBy).update();
    }

    public Block find(String subject) {
        return db.sql("SELECT reason, blocked_at, blocked_by FROM control_client_block WHERE subject = :s").param("s", subject)
                .query((rs, i) -> new Block(rs.getString(1), ClientRows.iso(rs, 2), rs.getString(3))).single();
    }

    public int delete(String subject) {
        return db.sql("DELETE FROM control_client_block WHERE subject = :s").param("s", subject).update();
    }
}
