package com.zangar.homeservices.control;

import com.zangar.homeservices.payments.PaymentRefundService;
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

    ControlDisputeRefunds(JdbcClient jdbc, PaymentRefundService refunds) {
        this.jdbc = jdbc;
        this.refunds = refunds;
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
        int remaining = jdbc.sql("SELECT amount_tenge - refunded_tenge FROM payment_intent WHERE id = :i").param("i", intent).query(Integer.class).single();
        if (amountTenge < 1 || amountTenge > remaining) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "refund_exceeds_payment", "The refund exceeds the refundable amount (" + remaining + ")");
        }
    }

    int refund(UUID disputeId, UUID key, int amountTenge, String actor, String reason) {
        UUID intent = intentOf(disputeId);
        refunds.refund(intent, amountTenge, key, actor);
        jdbc.sql("UPDATE payment_event SET payload = payload || jsonb_build_object('reason', CAST(:r AS text), 'disputeId', CAST(:d AS text))"
                        + " WHERE intent_id = :i AND refund_key = :k")
                .param("r", reason).param("d", disputeId.toString()).param("i", intent).param("k", key).update();
        return amountTenge;
    }

    void record(String actor, UUID key, UUID disputeId, String hash, String outcome, int refundedTenge) {
        jdbc.sql("INSERT INTO control_dispute_decision (actor_subject, idempotency_key, dispute_id, request_hash, outcome, refunded_tenge)"
                        + " VALUES (:a, :k, :d, :h, :o, :r)")
                .param("a", actor).param("k", key).param("d", disputeId).param("h", hash).param("o", outcome).param("r", refundedTenge).update();
    }
}
