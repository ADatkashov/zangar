package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.application.DirectPaymentViews.Page;
import com.zangar.homeservices.payments.application.DirectPaymentViews.ReturnView;
import com.zangar.homeservices.payments.domain.PaymentLifecycle;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.PaymentEventRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentReturnRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentReturnRepository.LockedIntent;
import java.util.List;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.stereotype.Service;
import com.zangar.homeservices.payments.domain.OrderRefunded;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/**
 * Money returned outside ZANGAR: requested (Control) -> sent (business) -> confirmed (client, or a Control
 * operator with a reason). Only a confirmed return counts as refunded. Every transition is written to the
 * append-only payment history.
 */
@Service
public class DirectReturns {
    private final PaymentReturnRepository returns;
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository history;

    private final ApplicationEventPublisher published;

    DirectReturns(PaymentReturnRepository returns, PaymentIntentRepository intents, PaymentEventRepository history,
                  ApplicationEventPublisher published) {
        this.published = published;
        this.returns = returns;
        this.intents = intents;
        this.history = history;
    }

    public List<ReturnView> of(UUID intentId) {
        return returns.ofIntent(intentId);
    }

    public List<ReturnView> ofOrder(UUID orderId) {
        return returns.ofOrder(orderId);
    }

    public Page page(String state, java.time.OffsetDateTime from, java.time.OffsetDateTime to, int limit, int offset) {
        var items = returns.page(state, from, to, limit, offset);
        var totals = returns.totals(state, from, to);
        return new Page(totals.count(), totals.amountTenge(), items);
    }

    public ReturnView get(UUID returnId) {
        return returns.find(returnId)
                .orElseThrow(() -> notFound("payment_return_not_found", "Return not found"));
    }

    /** What can still be asked back: the payment minus confirmed and open returns. */
    public int returnable(UUID intentId) {
        return returns.returnable(intentId);
    }

    /**
     * Control asks ({@code role = control}, state requested) or the business records (state sent) a return.
     * {@code amountTenge == null} means everything still returnable. A repeated key returns the first record.
     */
    @Transactional
    public ReturnView create(UUID intentId, Integer amountTenge, String reason, String method, String role, String actor, UUID key, UUID disputeId) {
        LockedIntent in = returns.lockIntent(intentId);
        if (key != null) {
            var prior = returns.byRequestKey(intentId, key);
            if (prior.isPresent()) {
                if (amountTenge != null && amountTenge != prior.get().amountTenge()) throw invalidState("Return key reused with a different amount");
                return get(prior.get().id());
            }
        }
        if (!PaymentModes.DIRECT.equals(in.mode()) || !List.of("succeeded", "partially_refunded").contains(in.status())) {
            throw invalidState("Only a confirmed direct payment can be returned");
        }
        int returnable = returnable(intentId);
        int amount = amountTenge == null ? returnable : amountTenge;
        if (amount < 1 || amount > returnable) throw invalidState("Return exceeds the amount still returnable");
        UUID id = UUID.randomUUID();
        boolean sent = "business".equals(role);
        returns.insert(id, intentId, amount, reason, method, role, actor, key, disputeId, sent);
        String event = sent ? "payment.return_sent" : "payment.return_requested";
        history.directEvent(intentId, event, role, actor, amount, method, reason);
        history.bookingEvent(in.orderId(), role, actor, sent ? "payment_return_sent" : "payment_return_requested");
        return get(id);
    }

    /** The business states it has returned the money for a request (or again after the client said it did not arrive). */
    @Transactional
    public ReturnView send(UUID returnId, String method, String actor) {
        ReturnView current = get(returnId);
        LockedIntent in = returns.lockIntent(current.intentId());
        current = get(returnId);
        if ("sent".equals(current.state())) return current;
        if (!List.of("requested", "rejected").contains(current.state())) throw invalidState("This return is closed");
        returns.markSent(returnId, method);
        history.directEvent(in.id(), "payment.return_sent", "business", actor, current.amountTenge(), method, null);
        history.bookingEvent(in.orderId(), "business", actor, "payment_return_sent");
        return get(returnId);
    }

    /** Confirmation of receipt by the client, or by a Control operator closing the case with a reason. */
    @Transactional
    public ReturnView confirm(UUID returnId, String role, String actor, String note) {
        ReturnView current = get(returnId);
        LockedIntent in = returns.lockIntent(current.intentId());
        current = get(returnId);
        if ("confirmed".equals(current.state())) return current;
        if (!List.of("sent", "rejected").contains(current.state())) throw invalidState("The business has not reported this return yet");
        returns.close(returnId, "confirmed", role, actor, note);
        int refunded = in.refunded() + current.amountTenge();
        intents.recordRefunded(in.id(), refunded, PaymentLifecycle.statusAfterRefund(refunded, in.amount()));
        history.directEvent(in.id(), "payment.return_confirmed", role, actor, current.amountTenge(), null, note);
        if (refunded == in.amount()) published.publishEvent(new OrderRefunded(in.orderId()));
        return get(returnId);
    }

    @Transactional
    public ReturnView reject(UUID returnId, String consumer, String reason) {
        ReturnView current = get(returnId);
        LockedIntent in = returns.lockIntent(current.intentId());
        current = get(returnId);
        if ("rejected".equals(current.state())) return current;
        if (!"sent".equals(current.state())) throw invalidState("There is no reported return to reject");
        returns.markRejected(returnId, reason);
        history.directEvent(in.id(), "payment.return_rejected", "consumer", consumer, current.amountTenge(), null, reason);
        history.bookingEvent(in.orderId(), "consumer", consumer, "payment_return_rejected");
        return get(returnId);
    }

    /** Control withdraws a request the business has not (successfully) fulfilled. */
    @Transactional
    public ReturnView cancel(UUID returnId, String actor, String note) {
        ReturnView current = get(returnId);
        LockedIntent in = returns.lockIntent(current.intentId());
        current = get(returnId);
        if ("cancelled".equals(current.state())) return current;
        if (!List.of("requested", "rejected").contains(current.state())) throw invalidState("This return cannot be cancelled");
        returns.close(returnId, "cancelled", "control", actor, note);
        history.directEvent(in.id(), "payment.return_cancelled", "control", actor, current.amountTenge(), null, note);
        return get(returnId);
    }
}
