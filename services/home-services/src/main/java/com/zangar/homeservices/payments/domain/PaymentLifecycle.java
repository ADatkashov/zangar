package com.zangar.homeservices.payments.domain;

import java.util.Optional;
import static com.zangar.homeservices.payments.domain.PaymentErrors.invalidState;

/** State machine of an online payment: provider callbacks and refunds. Amounts are integer tenge. */
public final class PaymentLifecycle {
    private PaymentLifecycle() {}

    private static boolean open(IntentRow in) {
        return "created".equals(in.status()) || "processing".equals(in.status());
    }

    /** True when a success callback has to settle the intent; false when it is already settled. */
    public static boolean succeeds(IntentRow in, Integer amount) {
        if (amount == null) throw invalidState("Missing captured amount");
        requireAmount(in, amount);
        if ("succeeded".equals(in.status()) || in.status().startsWith("partially") || "refunded".equals(in.status())) {
            // Already settled (e.g. synchronous confirm won the race): record the event, change nothing.
            return false;
        }
        if (open(in)) return true;
        throw invalidState("Payment cannot succeed in its current state");
    }

    public static boolean fails(IntentRow in, Integer amount) {
        requireAmount(in, amount);
        if (open(in)) return true;
        if ("failed".equals(in.status())) return false;
        throw invalidState("Payment cannot fail in its current state");
    }

    public static boolean cancels(IntentRow in, Integer amount) {
        requireAmount(in, amount);
        if (open(in)) return true;
        if ("cancelled".equals(in.status())) return false;
        throw invalidState("Payment cannot be cancelled in its current state");
    }

    public static boolean startsProcessing(IntentRow in, Integer amount) {
        requireAmount(in, amount);
        if ("created".equals(in.status())) return true;
        if ("processing".equals(in.status()) || "succeeded".equals(in.status())) return false;
        throw invalidState("Payment cannot move to processing in its current state");
    }

    public static void requireRefundable(IntentRow in) {
        if (!"succeeded".equals(in.status()) && !"partially_refunded".equals(in.status())) {
            throw invalidState("Only a succeeded payment can be refunded");
        }
    }

    /** The amount to refund: {@code requested}, or everything left when empty; it may never exceed what is retained. */
    public static int refundAmount(IntentRow in, Optional<Integer> requested) {
        int remaining = in.amount() - in.refunded();
        int amount = requested.orElse(remaining);
        if (amount < 1 || amount > remaining) {
            throw invalidState("Refund exceeds the charged amount");
        }
        return amount;
    }

    /** Payment status once {@code refunded} of {@code amount} has been given back. */
    public static String statusAfterRefund(int refunded, int amount) {
        return refunded == amount ? "refunded" : "partially_refunded";
    }

    private static void requireAmount(IntentRow in, Integer amount) {
        if (amount != null && amount != in.amount()) {
            throw invalidState("Webhook amount does not match the intent");
        }
    }
}
