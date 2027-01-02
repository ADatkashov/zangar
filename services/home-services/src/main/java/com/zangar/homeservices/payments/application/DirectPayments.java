package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.application.DirectPaymentViews.MethodOption;
import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.OrderMoney;
import com.zangar.homeservices.payments.domain.OrderPaid;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.OrderMoneyRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentEventRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.payments.infrastructure.PaymentSettingsRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.Optional;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;
import static com.zangar.homeservices.payments.domain.PaymentErrors.notFound;

/**
 * Direct payment lifecycle (ADR 019). No money passes through the service: it records what the client, the
 * business and its authorised specialist state. An order is paid only by a business-side confirmation, never
 * by the client's claim. No commission and no settlement legs are ever posted for a direct payment.
 */
@Service
public class DirectPayments {
    private final OrderMoneyRepository orders;
    private final PaymentModes modes;
    private final PaymentIntentRepository intents;
    private final PaymentEventRepository history;
    private final PaymentSettingsRepository settings;
    private final ApplicationEventPublisher events;

    public DirectPayments(OrderMoneyRepository orders, PaymentModes modes, PaymentIntentRepository intents,
                          PaymentEventRepository history, PaymentSettingsRepository settings, ApplicationEventPublisher events) {
        this.orders = orders;
        this.modes = modes;
        this.intents = intents;
        this.history = history;
        this.settings = settings;
        this.events = events;
    }

    private MethodOption offered(UUID partner, String method) {
        if (method == null) throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Choose a payment method");
        return settings.enabledMethods(partner).stream().filter(m -> m.kind().equals(method)).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "payment_method_unavailable", "The business does not accept this method"));
    }

    /** Opens a direct payment for a payable order. The caller holds the order lock. */
    public UUID open(OrderMoney order, String method, String actorRole, String actor, String key) {
        String instructions = "consumer".equals(actorRole) ? offered(order.partnerId(), method).instructions() : null;
        UUID id = UUID.randomUUID();
        intents.insertDirect(id, order, key, method, instructions);
        history.directEvent(id, "payment.created", actorRole, actor, order.amount(), method, null);
        return id;
    }

    /** A different choice on a payment not yet claimed; the same or no choice changes nothing. */
    public IntentView changeMethod(OrderMoney order, IntentView current, String method) {
        if (method == null || method.equals(current.method())) return current;
        if (!"created".equals(current.status())) throw invalidState("The method is fixed while the payment is being checked");
        intents.changeMethod(current.id(), method, offered(order.partnerId(), method).instructions());
        history.directEvent(current.id(), "payment.method_changed", "consumer", order.consumer(), current.amountTenge(), method, null);
        return intents.viewById(current.id());
    }

    /** An unfinished mock (test money) attempt must not block switching an environment to direct payment. */
    public boolean dropTestIntent(IntentView active) {
        if (!PaymentModes.ONLINE.equals(active.mode()) || !"mock".equals(active.provider())) return false;
        intents.markCancelled(active.id());
        history.directEvent(active.id(), "payment.cancelled", "system", "system", active.amountTenge(), null, "switched_to_direct");
        return true;
    }

    private IntentRow owned(String consumer, UUID intentId) {
        IntentRow in = intents.ownedIntent(consumer, intentId).orElseThrow(() -> notFound("payment_not_found", "Payment not found"));
        if (!PaymentModes.DIRECT.equals(in.mode())) throw invalidState("Not a direct payment");
        return in;
    }

    /** "I paid". Only asks the business to check; repeating it changes nothing. */
    @Transactional
    public IntentView claim(String consumer, UUID intentId) {
        // Order before intent, the same lock order as confirm and reject: the booking event needs the order row.
        if (!intents.ownedBy(intentId, consumer)) throw notFound("payment_not_found", "Payment not found");
        intents.byId(intentId).ifPresent(row -> orders.lockForClaim(row.orderId()));
        IntentRow in = owned(consumer, intentId);
        if ("processing".equals(in.status()) || "succeeded".equals(in.status())) return intents.viewById(intentId);
        if (!"created".equals(in.status())) throw invalidState("This payment is closed");
        intents.markClaimed(intentId);
        history.directEvent(intentId, "payment.claimed", "consumer", consumer, in.amount(), null, null);
        history.bookingEvent(in.orderId(), "consumer", consumer, "payment_claimed");
        return intents.viewById(intentId);
    }

    /** Runs under the intent lock taken by the caller (the client's cancel). */
    public IntentView cancel(IntentRow in, String consumer) {
        if ("cancelled".equals(in.status())) return intents.viewById(in.id());
        if (!"created".equals(in.status())) throw invalidState("Only a payment you have not reported as paid can be cancelled");
        intents.markCancelled(in.id());
        history.directEvent(in.id(), "payment.cancelled", "consumer", consumer, in.amount(), null, null);
        return intents.viewById(in.id());
    }

    /**
     * The business side states it received the money. The caller has already resolved tenant and authority.
     * Repeating a confirmation returns the recorded payment.
     */
    public void confirm(UUID orderId, String actorRole, String actor, int amountTenge, String method) {
        OrderMoney order = orders.of(orderId, true);
        if (order.consumer().equals(actor)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "self_confirmation", "You cannot confirm payment of your own order");
        }
        Optional<IntentView> latest = intents.latest(orderId);
        if (order.paid()) {
            requireAmount(latest.orElseThrow(), amountTenge);
            return;
        }
        UUID id;
        Optional<IntentView> active = intents.active(orderId);
        if (active.isPresent()) {
            // The client may be cancelling this attempt: lock it, then read its status again.
            intents.lockById(active.get().id());
            active = intents.active(orderId);
        }
        if (active.isPresent() && !(modes.direct() && dropTestIntent(active.get()))) {
            if (!PaymentModes.DIRECT.equals(active.get().mode())) throw invalidState("An online payment is in progress");
            requireAmount(active.get(), amountTenge);
            id = active.get().id();
        } else {
            if (!modes.direct()) throw invalidState("Direct payment is not available for this order");
            order.requirePayable();
            if (amountTenge != order.amount()) throw amountMismatch();
            id = open(order, method, actorRole, actor, null);
        }
        intents.markConfirmed(id, method, actor, actorRole);
        history.directEvent(id, "payment.confirmed", actorRole, actor, amountTenge, method, null);
        history.bookingEvent(orderId, "specialist".equals(actorRole) ? "pro" : "business", actor, "payment_confirmed");
        events.publishEvent(new OrderPaid(orderId));
    }

    /** The business did not receive the money the client reported. */
    public void reject(UUID orderId, String actor, String reason) {
        orders.of(orderId, true);
        IntentView in = intents.latest(orderId).orElseThrow(() -> notFound("payment_not_found", "No payment for this order yet"));
        if ("created".equals(in.status()) && in.rejectionReason() != null) return;
        if (!PaymentModes.DIRECT.equals(in.mode()) || !"processing".equals(in.status())) {
            throw invalidState("There is no reported payment to reject");
        }
        intents.markRejected(in.id(), reason);
        history.directEvent(in.id(), "payment.rejected", "business", actor, in.amountTenge(), null, reason);
        history.bookingEvent(orderId, "business", actor, "payment_rejected");
    }

    private static void requireAmount(IntentView view, int amountTenge) {
        if (view.amountTenge() != amountTenge) throw amountMismatch();
    }

    private static ApiException amountMismatch() {
        return new ApiException(HttpStatus.CONFLICT, "amount_mismatch", "The amount differs from the order; refresh and check");
    }
}
