package com.zangar.homeservices.disputes.application;

import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.PaymentRefundService;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Refund half of a dispute decision plus its idempotency ledger (V75). Always called inside the decision transaction. */
@Component
class ControlDisputeRefunds {
    private final JdbcClient jdbc;
    private final PaymentRefundService refunds;

    private final DirectReturns returns;

    ControlDisputeRefunds(JdbcClient jdbc, PaymentRefundService refunds, DirectReturns returns) {
        this.jdbc = jdbc;
        this.refunds = refunds;
        this.returns = returns;
    }

    static String hash(UUID dispute, String outcome, String resolution, Integer refundTenge) {
        try {
            String raw = String.join("\u0000", dispute.toString(), outcome, resolution, String.valueOf(refundTenge));
            return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(raw.getBytes(StandardCharsets.UTF_8)));
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** Refunded amount of an earlier decision made with this key, or empty. The same key for another request is a 409. */
    Optional<Integer> prior(String actor, UUID key, String hash) {
        var row = jdbc.sql("SELECT request_hash, refunded_tenge FROM control_dispute_decision WHERE actor_subject = :a AND idempotency_key = :k")
                .param("a", actor).param("k", key).query((rs, n) -> new Object[] {rs.getString(1), rs.getInt(2)}).optional();
        if (row.isEmpty()) return Optional.empty();
        if (!hash.equals(row.get()[0])) {
            throw new ApiException(HttpStatus.CONFLICT, "idempotency_conflict", "This Idempotency-Key was used for a different request");
        }
        return Optional.of((Integer) row.get()[1]);
    }

    private UUID intentOf(UUID disputeId) {
        return jdbc.sql("SELECT pi.id FROM payment_intent pi JOIN dispute d ON d.booking_id = pi.order_id WHERE d.id = :d"
                        + " AND pi.status IN ('succeeded','partially_refunded') ORDER BY pi.created_at DESC LIMIT 1 FOR UPDATE OF pi")
                .param("d", disputeId).query(UUID.class).optional()
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "no_refundable_payment", "The order has no refundable payment"));
    }

    /** Fails before the dispute is touched when the amount cannot be refunded, so the decision never half-applies. */
    void checkRefundable(UUID disputeId, int amountTenge) {
        UUID intent = intentOf(disputeId);
        int remaining = direct(intent) ? returns.returnable(intent)
                : jdbc.sql("SELECT amount_tenge - refunded_tenge FROM payment_intent WHERE id = :i").param("i", intent).query(Integer.class).single();
        if (amountTenge < 1 || amountTenge > remaining) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "refund_exceeds_payment", "The refund exceeds the refundable amount (" + remaining + ")");
        }
    }

    private boolean direct(UUID intent) {
        return "direct".equals(jdbc.sql("SELECT mode FROM payment_intent WHERE id = :i").param("i", intent).query(String.class).single());
    }

    /** What moved now and what the business was only asked to return (direct payments). */
    public record Result(int refundedTenge, int returnRequestedTenge) {}

    Result refund(UUID disputeId, UUID key, int amountTenge, String actor, String reason) {
        UUID intent = intentOf(disputeId);
        if (direct(intent)) {
            returns.create(intent, amountTenge, reason, null, "control", actor, key, disputeId);
            return new Result(0, amountTenge);
        }
        refunds.refund(intent, amountTenge, key, actor, reason, disputeId);
        return new Result(amountTenge, 0);
    }

    /** The return a decision made with this key asked for, or 0. */
    int requestedBy(UUID disputeId, UUID key) {
        return jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM payment_return WHERE dispute_id = :d AND request_key = :k")
                .param("d", disputeId).param("k", key).query(Integer.class).single();
    }

    void record(String actor, UUID key, UUID disputeId, String hash, String outcome, int refundedTenge) {
        jdbc.sql("INSERT INTO control_dispute_decision (actor_subject, idempotency_key, dispute_id, request_hash, outcome, refunded_tenge)"
                        + " VALUES (:a, :k, :d, :h, :o, :r)")
                .param("a", actor).param("k", key).param("d", disputeId).param("h", hash).param("o", outcome).param("r", refundedTenge).update();
    }
}
