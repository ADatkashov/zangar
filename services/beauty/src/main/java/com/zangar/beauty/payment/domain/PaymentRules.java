package com.zangar.beauty.payment.domain;

import com.zangar.beauty.web.ApiException;
import java.util.Set;
import org.springframework.http.HttpStatus;

/** Who may move a direct payment from which state. */
public final class PaymentRules {
    public static final String NOT_SELECTED = "not_selected";
    public static final String CREATED = "created";
    public static final String PROCESSING = "processing";
    public static final String SUCCEEDED = "succeeded";
    public static final String DISPUTED = "disputed";

    private static final Set<String> METHODS = Set.of("cash", "transfer", "partner_qr");
    private static final Set<String> NO_VISIT = Set.of("cancelled", "declined", "no_show");

    private PaymentRules() {}

    public static String checkedMethod(String method) {
        if (method == null || !METHODS.contains(method)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "payment_method_unavailable", "Payment method must be cash, transfer or partner_qr");
        }
        return method;
    }

    public static void requireVisit(String appointmentStatus) {
        if (NO_VISIT.contains(appointmentStatus)) throw invalidState();
    }

    /** Money is paid and confirmed only after the visit. */
    public static void requireVisitDone(String appointmentStatus) {
        if (!"completed".equals(appointmentStatus)) throw invalidState();
    }

    /**
     * A final amount is agreed before the work it pays for is over, for a visit that stands and whose money is not
     * yet on the way. A proposal left unanswered at completion lapses.
     */
    public static void requireFinalPriceOpen(String appointmentStatus, String paymentStatus) {
        if ("pending".equals(appointmentStatus) || "completed".equals(appointmentStatus) || PROCESSING.equals(paymentStatus) || SUCCEEDED.equals(paymentStatus)) {
            throw invalidState();
        }
        requireVisit(appointmentStatus);
    }

    public static boolean methodChangeable(String paymentStatus) {
        return CREATED.equals(paymentStatus) || DISPUTED.equals(paymentStatus);
    }

    public static ApiException invalidState() {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", "The payment cannot perform this action now");
    }
}
