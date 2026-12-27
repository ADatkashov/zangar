package com.zangar.homeservices.disputes.infrastructure;

import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The idempotency ledger of dispute decisions (V75) and the payment facts a refund decision reads. */
@Repository
public class DisputeDecisionRepository {
    private final JdbcClient jdbc;

    DisputeDecisionRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record Prior(String requestHash, int refundedTenge) {}

    public Optional<Prior> prior(String actor, UUID key) {
        return jdbc.sql("SELECT request_hash, refunded_tenge FROM control_dispute_decision WHERE actor_subject = :a AND idempotency_key = :k")
                .param("a", actor).param("k", key).query((rs, n) -> new Prior(rs.getString(1), rs.getInt(2))).optional();
    }

    /** The paid intent of the disputed order, locked for the refund. */
    public Optional<UUID> lockIntent(UUID disputeId) {
        return jdbc.sql("SELECT pi.id FROM payment_intent pi JOIN dispute d ON d.booking_id = pi.order_id WHERE d.id = :d"
                        + " AND pi.status IN ('succeeded','partially_refunded') ORDER BY pi.created_at DESC LIMIT 1 FOR UPDATE OF pi")
                .param("d", disputeId).query(UUID.class).optional();
    }

    public int remaining(UUID intent) {
        return jdbc.sql("SELECT amount_tenge - refunded_tenge FROM payment_intent WHERE id = :i").param("i", intent).query(Integer.class).single();
    }

    public String mode(UUID intent) {
        return jdbc.sql("SELECT mode FROM payment_intent WHERE id = :i").param("i", intent).query(String.class).single();
    }

    /** The return a decision made with this key asked for, or 0. */
    public int requestedBy(UUID disputeId, UUID key) {
        return jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM payment_return WHERE dispute_id = :d AND request_key = :k")
                .param("d", disputeId).param("k", key).query(Integer.class).single();
    }

    public void record(String actor, UUID key, UUID disputeId, String hash, String outcome, int refundedTenge) {
        jdbc.sql("INSERT INTO control_dispute_decision (actor_subject, idempotency_key, dispute_id, request_hash, outcome, refunded_tenge)"
                        + " VALUES (:a, :k, :d, :h, :o, :r)")
                .param("a", actor).param("k", key).param("d", disputeId).param("h", hash).param("o", outcome).param("r", refundedTenge).update();
    }
}
