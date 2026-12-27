package com.zangar.homeservices.notifications.application;

import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertTrue;

class PushBackoffTest {
    @Test void jitterStaysInsideExponentiallyGrowingWindow() {
        for (int i = 1; i <= 7; i++) {
            long minimum = 60L << (i - 1);
            long delay = PushWorker.retrySeconds(i);
            assertTrue(delay >= minimum && delay < minimum + minimum / 2);
        }
    }
}
