package com.zangar.homeservices.disputes.application.control;

import com.zangar.homeservices.disputes.infrastructure.DisputeDecisionRepository;
import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.PaymentRefundService;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Refund half of a dispute decision plus its idempotency ledger (V75). Always called inside the decision transaction. */
@Component
class ControlDisputeRefunds {
    private final DisputeDecisionRepository ledger;
    private final PaymentRefundService refunds;

    private final DirectReturns returns;

    ControlDisputeRefunds(DisputeDecisionRepository ledger, PaymentRefundService refunds, DirectReturns returns) {
        this.ledger = ledger;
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
        var row = ledger.prior(actor, key);
        if (row.isEmpty()) return Optional.empty();
        if (!hash.equals(row.get().requestHash())) {
            throw new ApiException(HttpStatus.CONFLICT, "idempotency_conflict", "This Idempotency-Key was used for a different request");
        }
        return Optional.of(row.get().refundedTenge());
    }

    private UUID intentOf(UUID disputeId) {
        return ledger.lockIntent(disputeId)
                .orElseThrow(() -> new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "no_refundable_payment", "The order has no refundable payment"));
    }

    /** Fails before the dispute is touched when the amount cannot be refunded, so the decision never half-applies. */
    void checkRefundable(UUID disputeId, int amountTenge) {
        UUID intent = intentOf(disputeId);
        int remaining = direct(intent) ? returns.returnable(intent) : ledger.remaining(intent);
        if (amountTenge < 1 || amountTenge > remaining) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "refund_exceeds_payment", "The refund exceeds the refundable amount (" + remaining + ")");
        }
    }

    private boolean direct(UUID intent) {
        return "direct".equals(ledger.mode(intent));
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
        return ledger.requestedBy(disputeId, key);
    }

    void record(String actor, UUID key, UUID disputeId, String hash, String outcome, int refundedTenge) {
        ledger.record(actor, key, disputeId, hash, outcome, refundedTenge);
    }
}
