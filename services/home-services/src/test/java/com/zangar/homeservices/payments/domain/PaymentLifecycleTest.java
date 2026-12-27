package com.zangar.homeservices.payments.domain;

import com.zangar.homeservices.web.ApiException;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

class PaymentLifecycleTest {
    private static IntentRow intent(String status, int refunded) {
        return new IntentRow(UUID.randomUUID(), UUID.randomUUID(), "consumer", "mock", "ref", 10_000, 0, refunded,
                status, "KZT", "key", null, null, "online");
    }

    @Test void callbacksSettleOnceAndRejectWrongAmountsOrStates() {
        assertTrue(PaymentLifecycle.succeeds(intent("processing", 0), 10_000));
        assertFalse(PaymentLifecycle.succeeds(intent("succeeded", 0), 10_000));
        assertThrows(ApiException.class, () -> PaymentLifecycle.succeeds(intent("created", 0), null));
        assertThrows(ApiException.class, () -> PaymentLifecycle.succeeds(intent("created", 0), 9_999));
        assertThrows(ApiException.class, () -> PaymentLifecycle.succeeds(intent("failed", 0), 10_000));
        assertFalse(PaymentLifecycle.fails(intent("failed", 0), null));
        assertFalse(PaymentLifecycle.cancels(intent("cancelled", 0), null));
        assertThrows(ApiException.class, () -> PaymentLifecycle.cancels(intent("succeeded", 0), null));
        assertTrue(PaymentLifecycle.startsProcessing(intent("created", 0), null));
        assertFalse(PaymentLifecycle.startsProcessing(intent("succeeded", 0), null));
    }

    @Test void refundsNeverExceedWhatIsRetained() {
        var partly = intent("partially_refunded", 4_000);
        PaymentLifecycle.requireRefundable(partly);
        assertEquals(6_000, PaymentLifecycle.refundAmount(partly, Optional.empty()));
        assertEquals(1, PaymentLifecycle.refundAmount(partly, Optional.of(1)));
        assertThrows(ApiException.class, () -> PaymentLifecycle.refundAmount(partly, Optional.of(6_001)));
        assertThrows(ApiException.class, () -> PaymentLifecycle.refundAmount(partly, Optional.of(0)));
        assertThrows(ApiException.class, () -> PaymentLifecycle.requireRefundable(intent("created", 0)));
        assertEquals("partially_refunded", PaymentLifecycle.statusAfterRefund(9_999, 10_000));
        assertEquals("refunded", PaymentLifecycle.statusAfterRefund(10_000, 10_000));
    }
}
