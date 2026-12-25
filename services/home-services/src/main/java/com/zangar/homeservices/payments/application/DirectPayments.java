package com.zangar.homeservices.payments.application;

import com.zangar.homeservices.payments.domain.IntentRow;
import com.zangar.homeservices.payments.domain.OrderPaid;
import com.zangar.homeservices.payments.domain.PaymentModes;
import com.zangar.homeservices.payments.infrastructure.PaymentIntentRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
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
    public static final String METHODS = "kaspi_qr|remote|cash|card_pos|other";

    record MethodOption(String kind, String instructions) {}

    record HistoryEntry(String type, String at, String actorRole, Integer amountTenge, String reason) {}

    private final JdbcClient jdbc;
    private final PaymentModes modes;
    private final PaymentIntentRepository intents;
    private final ApplicationEventPublisher events;

    public DirectPayments(JdbcClient jdbc, PaymentModes modes, PaymentIntentRepository intents, ApplicationEventPublisher events) {
        this.jdbc = jdbc;
        this.modes = modes;
        this.intents = intents;
        this.events = events;
    }

    /** What the business accepts; a business that never configured anything accepts cash. */
    List<MethodOption> enabledMethods(UUID partner) {
        boolean configured = jdbc.sql("SELECT count(*) FROM partner_payment_method WHERE partner_id = :p")
                .param("p", partner).query(Long.class).single() > 0;
        if (!configured) return List.of(new MethodOption("cash", null));
        return jdbc.sql("""
                        SELECT kind, instructions FROM partner_payment_method WHERE partner_id = :p AND enabled
                        ORDER BY array_position(ARRAY['kaspi_qr','remote','cash','card_pos','other'], kind)
                        """)
                .param("p", partner).query((rs, n) -> new MethodOption(rs.getString(1), rs.getString(2))).list();
    }

    private MethodOption offered(UUID partner, String method) {
        if (method == null) throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Choose a payment method");
        return enabledMethods(partner).stream().filter(m -> m.kind().equals(method)).findFirst()
                .orElseThrow(() -> new ApiException(HttpStatus.CONFLICT, "payment_method_unavailable", "The business does not accept this method"));
    }

    /** Opens a direct payment for a payable order. The caller holds the order lock. */
    UUID open(OrderMoney order, String method, String actorRole, String actor, String key) {
        String instructions = "consumer".equals(actorRole) ? offered(order.partnerId(), method).instructions() : null;
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO payment_intent(id, order_id, consumer_subject, provider, amount_tenge, commission_tenge, status,
                                                   idempotency_key, pricing_model, commission_bps, settlement_partner_id, mode, method, instructions)
                        VALUES (:id, :order, :c, 'direct', :amount, 0, 'created', :key, 2, 0, :partner, 'direct', :method, :instructions)
                        """)
                .param("id", id).param("order", order.orderId()).param("c", order.consumer()).param("amount", order.amount())
                .param("key", key).param("partner", order.partnerId()).param("method", method).param("instructions", instructions).update();
        record(id, "payment.created", actorRole, actor, order.amount(), method, null);
        return id;
    }

    /** A different choice on a payment not yet claimed; the same or no choice changes nothing. */
    IntentView changeMethod(OrderMoney order, IntentView current, String method) {
        if (method == null || method.equals(current.method())) return current;
        if (!"created".equals(current.status())) throw invalidState("The method is fixed while the payment is being checked");
        jdbc.sql("UPDATE payment_intent SET method = :m, instructions = :i, updated_at = current_timestamp WHERE id = :id AND status = 'created'")
                .param("m", method).param("i", offered(order.partnerId(), method).instructions()).param("id", current.id()).update();
        record(current.id(), "payment.method_changed", "consumer", order.consumer(), current.amountTenge(), method, null);
        return intents.viewById(current.id());
    }

    /** An unfinished mock (test money) attempt must not block switching an environment to direct payment. */
    boolean dropTestIntent(IntentView active) {
        if (!PaymentModes.ONLINE.equals(active.mode()) || !"mock".equals(active.provider())) return false;
        jdbc.sql("UPDATE payment_intent SET status = 'cancelled', updated_at = current_timestamp WHERE id = :id")
                .param("id", active.id()).update();
        record(active.id(), "payment.cancelled", "system", "system", active.amountTenge(), null, "switched_to_direct");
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
        IntentRow in = owned(consumer, intentId);
        if ("processing".equals(in.status()) || "succeeded".equals(in.status())) return intents.viewById(intentId);
        if (!"created".equals(in.status())) throw invalidState("This payment is closed");
        jdbc.sql("""
                        UPDATE payment_intent SET status = 'processing', claimed_at = clock_timestamp(), rejected_at = NULL,
                               rejection_reason = NULL, updated_at = current_timestamp WHERE id = :id
                        """).param("id", intentId).update();
        record(intentId, "payment.claimed", "consumer", consumer, in.amount(), null, null);
        bookingEvent(in.orderId(), "consumer", consumer, "payment_claimed");
        return intents.viewById(intentId);
    }

    /** Runs under the intent lock taken by {@link PaymentsService#cancel}. */
    IntentView cancel(IntentRow in, String consumer) {
        if ("cancelled".equals(in.status())) return intents.viewById(in.id());
        if (!"created".equals(in.status())) throw invalidState("Only a payment you have not reported as paid can be cancelled");
        jdbc.sql("UPDATE payment_intent SET status = 'cancelled', updated_at = current_timestamp WHERE id = :id").param("id", in.id()).update();
        record(in.id(), "payment.cancelled", "consumer", consumer, in.amount(), null, null);
        return intents.viewById(in.id());
    }

    /**
     * The business side states it received the money. The caller has already resolved tenant and authority.
     * Repeating a confirmation returns the recorded payment.
     */
    public void confirm(UUID orderId, String actorRole, String actor, int amountTenge, String method) {
        OrderMoney order = OrderMoney.of(jdbc, orderId, true);
        if (order.consumer().equals(actor)) {
            throw new ApiException(HttpStatus.FORBIDDEN, "self_confirmation", "You cannot confirm payment of your own order");
        }
        Optional<IntentView> latest = latest(orderId);
        if (order.paid()) {
            requireAmount(latest.orElseThrow(), amountTenge);
            return;
        }
        UUID id;
        Optional<IntentView> active = intents.active(orderId);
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
        jdbc.sql("""
                        UPDATE payment_intent SET status = 'succeeded', method = :m, confirmed_at = clock_timestamp(), confirmed_by = :a,
                               confirmed_by_role = :r, rejected_at = NULL, rejection_reason = NULL, updated_at = current_timestamp
                        WHERE id = :id
                        """)
                .param("m", method).param("a", actor).param("r", actorRole).param("id", id).update();
        record(id, "payment.confirmed", actorRole, actor, amountTenge, method, null);
        bookingEvent(orderId, "specialist".equals(actorRole) ? "pro" : "business", actor, "payment_confirmed");
        events.publishEvent(new OrderPaid(orderId));
    }

    /** The business did not receive the money the client reported. */
    public void reject(UUID orderId, String actor, String reason) {
        OrderMoney.of(jdbc, orderId, true);
        IntentView in = latest(orderId).orElseThrow(() -> notFound("payment_not_found", "No payment for this order yet"));
        if ("created".equals(in.status()) && in.rejectionReason() != null) return;
        if (!PaymentModes.DIRECT.equals(in.mode()) || !"processing".equals(in.status())) {
            throw invalidState("There is no reported payment to reject");
        }
        jdbc.sql("""
                        UPDATE payment_intent SET status = 'created', rejected_at = clock_timestamp(), rejection_reason = :why,
                               updated_at = current_timestamp WHERE id = :id
                        """).param("why", reason).param("id", in.id()).update();
        record(in.id(), "payment.rejected", "business", actor, in.amountTenge(), null, reason);
        bookingEvent(orderId, "business", actor, "payment_rejected");
    }

    private static void requireAmount(IntentView view, int amountTenge) {
        if (view.amountTenge() != amountTenge) throw amountMismatch();
    }

    private static ApiException amountMismatch() {
        return new ApiException(HttpStatus.CONFLICT, "amount_mismatch", "The amount differs from the order; refresh and check");
    }

    /** The paid attempt if there is one, else the newest. */
    Optional<IntentView> latest(UUID orderId) {
        return jdbc.sql("SELECT " + PaymentIntentRepository.VIEW_COLUMNS + PaymentIntentRepository.VIEW_FROM
                        + "WHERE pi.order_id = :o ORDER BY (pi.confirmed_at IS NOT NULL OR pi.status = 'succeeded') DESC, pi.created_at DESC LIMIT 1")
                .param("o", orderId).query(PaymentIntentRepository::view).optional();
    }

    /** Public history of one payment: roles only, never who the person is. */
    List<HistoryEntry> history(UUID intentId) {
        return jdbc.sql("""
                        SELECT type, created_at, payload->>'actorRole' AS role, (payload->>'amountTenge')::integer AS amount,
                               payload->>'reason' AS reason
                        FROM payment_event WHERE intent_id = :i AND provider_event_id IS NULL ORDER BY created_at, id
                        """)
                .param("i", intentId)
                .query((rs, n) -> new HistoryEntry(rs.getString("type"), PaymentIntentRepository.iso(rs, "created_at"),
                        rs.getString("role"), (Integer) rs.getObject("amount"), rs.getString("reason")))
                .list();
    }

    void record(UUID intentId, String type, String actorRole, String actor, int amountTenge, String method, String reason) {
        jdbc.sql("""
                        INSERT INTO payment_event(id, intent_id, type, payload, created_at)
                        VALUES (:id, :intent, :type, jsonb_strip_nulls(jsonb_build_object('provider', 'direct',
                                'actorRole', CAST(:role AS text), 'actor', CAST(:actor AS text), 'amountTenge', CAST(:amount AS integer),
                                'method', CAST(:method AS text), 'reason', CAST(:reason AS text))), clock_timestamp())
                        """)
                .param("id", UUID.randomUUID()).param("intent", intentId).param("type", type).param("role", actorRole)
                .param("actor", actor).param("amount", amountTenge).param("method", method).param("reason", reason).update();
    }

    /** Timeline and notifications follow booking events; the order itself stays completed. */
    void bookingEvent(UUID orderId, String role, String subject, String action) {
        jdbc.sql("""
                        INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, from_status, to_status)
                        VALUES (:b, :r, :s, :a, 'completed', 'completed')
                        """)
                .param("b", orderId).param("r", role).param("s", subject).param("a", action).update();
    }
}
