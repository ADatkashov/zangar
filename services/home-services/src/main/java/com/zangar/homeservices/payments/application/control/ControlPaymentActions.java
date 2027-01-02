package com.zangar.homeservices.payments.application.control;

import com.zangar.homeservices.payments.application.DirectPaymentViews;
import com.zangar.homeservices.payments.application.DirectReturns;
import com.zangar.homeservices.payments.application.IntentView;
import com.zangar.homeservices.payments.application.PaymentRefundService;
import com.zangar.homeservices.payments.application.control.ControlFinanceDtos.PaymentDetail;
import com.zangar.homeservices.payments.domain.FinanceQuery;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.ControlPaymentRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Money movements an operator may order, each audited in the same transaction. */
@Service
public class ControlPaymentActions {
    private final ControlPaymentRepository payments;
    private final ControlPaymentQueries queries;
    private final PaymentRefundService refunds;
    private final DirectReturns returns;

    public ControlPaymentActions(ControlPaymentRepository payments, ControlPaymentQueries queries, PaymentRefundService refunds,
                                 DirectReturns returns) {
        this.payments = payments;
        this.queries = queries;
        this.refunds = refunds;
        this.returns = returns;
    }

    /**
     * Refund with a mandatory reason and a mandatory {@code Idempotency-Key} (a UUID the client generates per submit attempt).
     * A retry with the same key and amount returns the current payment without acting twice; the same key with another
     * amount is a 409. For a direct payment no money can move here: this asks the business to return it.
     */
    @Transactional
    public PaymentDetail refund(Jwt actor, UUID id, String key, Integer amountTenge, String reason) {
        UUID refundKey = parseKey(key);
        String mode = payments.mode(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "payment_not_found", "Payment not found"));
        boolean direct = PaymentModes.DIRECT.equals(mode);
        payments.lock(id); // parallel retries of one key must not both see "first time" and audit twice
        boolean replay = payments.refundKeyUsed(id, refundKey, direct);
        if (direct) {
            returns.create(id, amountTenge, reason.strip(), null, "control", actor.getSubject(), refundKey, null);
        } else {
            refunds.refund(id, amountTenge, refundKey, actor.getSubject(), reason.strip(), null);
        }
        if (!replay) payments.audit(actor, direct ? "finance.return_request" : "finance.refund", id);
        return queries.payment(id);
    }

    /** The older provider-refund endpoint: the key stays optional there, the Control audit row does not. */
    @Transactional
    public IntentView providerRefund(Jwt actor, UUID id, Integer amountTenge, UUID key) {
        payments.lock(id);
        boolean replay = key != null && payments.refundKeyUsed(id, key, false);
        IntentView result = refunds.refund(id, amountTenge, key, actor.getSubject());
        if (!replay) payments.audit(actor, "finance.refund", id);
        return result;
    }

    public DirectPaymentViews.Page paymentReturns(String state, java.time.OffsetDateTime from, java.time.OffsetDateTime to,
                                                  int limit, int offset) {
        FinanceQuery.page(limit, offset, 100);
        return returns.page(state == null || state.isBlank() ? null : state, from, to, limit, offset);
    }

    @Transactional
    public PaymentDetail confirmReturn(Jwt actor, UUID returnId, String reason) {
        UUID intent = returns.confirm(returnId, "control", actor.getSubject(), reason.strip()).intentId();
        payments.audit(actor, "finance.return_confirm", returnId);
        return queries.payment(intent);
    }

    @Transactional
    public PaymentDetail cancelReturn(Jwt actor, UUID returnId, String reason) {
        UUID intent = returns.cancel(returnId, actor.getSubject(), reason.strip()).intentId();
        payments.audit(actor, "finance.return_cancel", returnId);
        return queries.payment(intent);
    }

    private static UUID parseKey(String key) {
        try {
            if (key != null) return UUID.fromString(key.strip());
        } catch (IllegalArgumentException ignored) {
            // falls through to the error below
        }
        throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_idempotency_key", "Idempotency-Key must be a UUID");
    }
}
