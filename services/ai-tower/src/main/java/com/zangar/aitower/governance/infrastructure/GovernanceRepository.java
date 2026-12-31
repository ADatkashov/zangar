package com.zangar.aitower.governance.infrastructure;

import static com.zangar.aitower.shared.Db.instant;
import static com.zangar.aitower.shared.Db.ts;

import com.zangar.aitower.governance.domain.Approval;
import java.math.BigDecimal;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class GovernanceRepository {
    private final JdbcClient jdbc;

    GovernanceRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void add(Approval a) {
        jdbc.sql("INSERT INTO approval (id, task_id, operation, params_hash, status, requested_at) VALUES (?, ?, ?, ?, ?, ?)")
                .params(a.id(), a.taskId(), a.operation(), a.paramsHash(), a.status(), ts(a.requestedAt())).update();
    }

    public List<Approval> list() {
        return jdbc.sql("SELECT * FROM approval ORDER BY requested_at DESC LIMIT 200").query(Approval.class).list();
    }

    public Optional<Approval> get(UUID id) {
        return jdbc.sql("SELECT * FROM approval WHERE id = ?").param(id).query(Approval.class).optional();
    }

    public long pending() {
        return jdbc.sql("SELECT count(*) FROM approval WHERE status = 'PENDING'").query(Long.class).single();
    }

    /** Only a pending request can be decided. */
    public int decide(UUID id, String status, BigDecimal limitUsd, Instant at, Instant expiresAt, String note) {
        return jdbc.sql("""
                UPDATE approval SET status = ?, limit_usd = ?, decided_at = ?, expires_at = ?, note = ?
                WHERE id = ? AND status = 'PENDING'
                """).params(status, limitUsd, ts(at), ts(expiresAt), note, id).update();
    }

    /** Single use: consumes one unexpired approval of exactly these parameters. */
    public boolean consume(UUID taskId, String paramsHash, Instant now) {
        return jdbc.sql("""
                UPDATE approval SET status = 'CONSUMED' WHERE id = (
                    SELECT id FROM approval WHERE task_id = ? AND params_hash = ? AND status = 'APPROVED' AND expires_at > ?
                    LIMIT 1 FOR UPDATE SKIP LOCKED)
                """).params(taskId, paramsHash, ts(now)).update() == 1;
    }

    /** A request still waiting, or an unexpired approval not yet used. */
    public boolean open(UUID taskId, String paramsHash, Instant now) {
        return jdbc.sql("""
                SELECT count(*) FROM approval WHERE task_id = ? AND params_hash = ?
                    AND (status = 'PENDING' OR (status = 'APPROVED' AND expires_at > ?))
                """).params(taskId, paramsHash, ts(now)).query(Long.class).single() > 0;
    }

    /** Whether the owner's latest answer for this operation was no. */
    public boolean refused(UUID taskId, String paramsHash) {
        return jdbc.sql("SELECT status FROM approval WHERE task_id = ? AND params_hash = ? ORDER BY requested_at DESC LIMIT 1")
                .params(taskId, paramsHash).query(String.class).optional().map("REJECTED"::equals).orElse(false);
    }

    public boolean emergencyStop() {
        return jdbc.sql("SELECT emergency_stop FROM control_state").query(Boolean.class).single();
    }

    public Instant changedAt() {
        return jdbc.sql("SELECT changed_at FROM control_state").query((rs, i) -> instant(rs, "changed_at")).single();
    }

    public void setEmergencyStop(boolean on, String reason, Instant at) {
        jdbc.sql("UPDATE control_state SET emergency_stop = ?, reason = ?, changed_at = ?").params(on, reason, ts(at)).update();
    }
}
