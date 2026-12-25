package com.zangar.homeservices.marketing.ai.infrastructure;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.ai.application.AiModels.Approval;

/** Approval requests (mkt_ai_approval); approved parameters are kept immutable by a database trigger. */
@Repository
public class AiApprovalRepository {
    private static final String COLS = "id, action_type, kind, status, params->>'campaignId', spend_tenge, rationale, requested_by, decided_by, "
            + "decision_note, failure_code, expires_at, created_at";

    private final JdbcClient jdbc;

    AiApprovalRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private Approval map(java.sql.ResultSet rs) throws java.sql.SQLException {
        return new Approval(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), UUID.fromString(rs.getString(5)),
                rs.getLong(6), rs.getString(7), rs.getString(8), rs.getString(9), rs.getString(10), rs.getString(11),
                rs.getObject(12, OffsetDateTime.class).toString(), rs.getObject(13, OffsetDateTime.class).toString());
    }

    public List<Approval> list(String status) {
        return jdbc.sql("SELECT " + COLS + " FROM mkt_ai_approval WHERE (CAST(:s AS text) IS NULL OR status = :s) ORDER BY created_at DESC LIMIT 200")
                .param("s", status).query((rs, n) -> map(rs)).list();
    }

    public Optional<Approval> find(UUID id) {
        return jdbc.sql("SELECT " + COLS + " FROM mkt_ai_approval WHERE id = :id").param("id", id).query((rs, n) -> map(rs)).optional();
    }

    public Optional<UUID> findByIdempotencyKey(String actor, String idempotencyKey) {
        return jdbc.sql("SELECT id FROM mkt_ai_approval WHERE requested_by = :a AND idempotency_key = :k")
                .param("a", actor).param("k", idempotencyKey).query(UUID.class).optional();
    }

    public void insert(UUID id, String kind, String paramsJson, long spend, String rationale, String idempotencyKey, String actor,
                       OffsetDateTime expiresAt) {
        jdbc.sql("""
                INSERT INTO mkt_ai_approval (id, action_type, kind, status, params, spend_tenge, rationale, idempotency_key, requested_by, expires_at)
                VALUES (:id, 'launch_campaign', :k, 'PENDING_APPROVAL', CAST(:p AS jsonb), :sp, :r, :ik, :a, :exp)
                """).param("id", id).param("k", kind).param("p", paramsJson)
                .param("sp", spend).param("r", rationale).param("ik", idempotencyKey).param("a", actor)
                .param("exp", expiresAt).update();
    }

    /** Returns 0 when the status is no longer {@code from}. */
    public int decide(UUID id, String from, String to, String actor, String note) {
        return jdbc.sql("UPDATE mkt_ai_approval SET status = :to, decided_by = :a, decided_at = current_timestamp, decision_note = :n "
                        + "WHERE id = :id AND status = :from")
                .param("to", to).param("a", actor).param("n", note).param("id", id).param("from", from).update();
    }

    /** Atomic claim, so a double click or retry cannot execute twice. */
    public int claim(UUID id) {
        return jdbc.sql("UPDATE mkt_ai_approval SET status = 'EXECUTING' WHERE id = :id AND status = 'APPROVED'").param("id", id).update();
    }

    public void markExecuted(UUID id) {
        jdbc.sql("UPDATE mkt_ai_approval SET status = 'EXECUTED', executed_at = current_timestamp WHERE id = :id").param("id", id).update();
    }

    public void markFailed(UUID id, String code) {
        jdbc.sql("UPDATE mkt_ai_approval SET status = 'FAILED', failure_code = :c WHERE id = :id")
                .param("c", code).param("id", id).update();
    }

    public void expireDue() {
        jdbc.sql("UPDATE mkt_ai_approval SET status = 'EXPIRED' WHERE status IN ('PENDING_APPROVAL', 'APPROVED') AND expires_at < current_timestamp").update();
    }

    public long executedSpend(boolean todayOnly) {
        return jdbc.sql("SELECT coalesce(sum(spend_tenge), 0) FROM mkt_ai_approval WHERE status = 'EXECUTED' AND kind = 'EXTERNAL_SPEND'"
                + (todayOnly ? " AND executed_at >= date_trunc('day', current_timestamp)" : "")).query(Long.class).single();
    }
}
