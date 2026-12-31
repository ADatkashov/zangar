package com.zangar.aitower.task.infrastructure;

import static com.zangar.aitower.shared.Db.array;
import static com.zangar.aitower.shared.Db.instant;
import static com.zangar.aitower.shared.Db.list;
import static com.zangar.aitower.shared.Db.ts;

import com.zangar.aitower.task.domain.Run;
import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class RunRepository {
    private final JdbcClient jdbc;

    RunRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Serialises claims so that limits and path leases are checked against a stable picture. */
    public void lockScheduler() {
        jdbc.sql("SELECT pg_advisory_xact_lock(hashtext('ai-tower.scheduler'))").query((rs, i) -> 0).single();
    }

    public void add(Run r) {
        jdbc.sql("""
                INSERT INTO run (id, task_id, agent_id, principal_id, lease_token, lease_until, state, started_at)
                VALUES (?, ?, ?, ?, ?, ?, 'CLAIMED', ?)
                """).params(r.id(), r.taskId(), r.agentId(), r.principalId(), r.leaseToken(), ts(r.leaseUntil()),
                ts(r.startedAt())).update();
    }

    public Optional<Run> lock(UUID id) {
        return jdbc.sql("SELECT * FROM run WHERE id = ? FOR UPDATE").param(id).query((rs, i) -> run(rs)).optional();
    }

    public List<Run> live() {
        return jdbc.sql("SELECT * FROM run WHERE state IN ('CLAIMED', 'ACKNOWLEDGED')").query((rs, i) -> run(rs)).list();
    }

    public List<Run> expired(Instant now) {
        return jdbc.sql("SELECT * FROM run WHERE state IN ('CLAIMED', 'ACKNOWLEDGED') AND lease_until <= ? FOR UPDATE SKIP LOCKED")
                .param(ts(now)).query((rs, i) -> run(rs)).list();
    }

    public List<Run> forTask(UUID taskId) {
        return jdbc.sql("SELECT * FROM run WHERE task_id = ? ORDER BY started_at").param(taskId).query((rs, i) -> run(rs)).list();
    }

    public long startedSince(Instant since) {
        return jdbc.sql("SELECT count(*) FROM run WHERE started_at >= ?").param(ts(since)).query(Long.class).single();
    }

    /** Sum of what runtimes reported; an estimate unless the basis says otherwise. */
    public BigDecimal reportedCost() {
        return jdbc.sql("SELECT coalesce(sum(cost_usd), 0) FROM run").query(BigDecimal.class).single();
    }

    public void acknowledge(UUID id, String sessionId, Instant leaseUntil) {
        jdbc.sql("UPDATE run SET state = 'ACKNOWLEDGED', session_id = ?, lease_until = ? WHERE id = ?")
                .params(sessionId, ts(leaseUntil), id).update();
    }

    public void extend(UUID id, Instant leaseUntil) {
        jdbc.sql("UPDATE run SET lease_until = ? WHERE id = ?").params(ts(leaseUntil), id).update();
    }

    public void requestCancel(UUID taskId) {
        jdbc.sql("UPDATE run SET cancel_requested = true WHERE task_id = ? AND state IN ('CLAIMED', 'ACKNOWLEDGED')")
                .param(taskId).update();
    }

    public void finish(Run r) {
        jdbc.sql("""
                UPDATE run SET state = ?, summary = ?, evidence = ?, error_code = ?, cost_usd = ?, cost_basis = ?,
                    finished_at = ? WHERE id = ?
                """).params(r.state(), r.summary(), array(r.evidence()), r.errorCode(), r.costUsd(), r.costBasis(),
                ts(r.finishedAt()), r.id()).update();
    }

    private static Run run(ResultSet rs) throws SQLException {
        return new Run(rs.getObject("id", UUID.class), rs.getObject("task_id", UUID.class), rs.getString("agent_id"),
                rs.getObject("principal_id", UUID.class), rs.getObject("lease_token", UUID.class), instant(rs, "lease_until"),
                rs.getString("state"), rs.getBoolean("cancel_requested"), rs.getString("session_id"), rs.getString("summary"),
                list(rs, "evidence"), rs.getString("error_code"), rs.getBigDecimal("cost_usd"), rs.getString("cost_basis"),
                instant(rs, "started_at"), instant(rs, "finished_at"));
    }
}
