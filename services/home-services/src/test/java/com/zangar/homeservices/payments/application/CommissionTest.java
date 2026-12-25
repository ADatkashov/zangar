package com.zangar.homeservices.payments.application;

import org.junit.jupiter.api.Test;
import static com.zangar.homeservices.payments.infrastructure.SettlementLedger.commissionFor;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

class CommissionTest {
    @Test void ratesAndRounding() {
        assertEquals(0, commissionFor(15_000, 0));
        assertEquals(750, commissionFor(15_000, 500));
        assertEquals(1050, commissionFor(15_000, 700));
        assertEquals(1500, commissionFor(15_000, 1000));
        assertEquals(1, commissionFor(1, 5000));
        assertEquals(0, commissionFor(1, 4999));
        assertEquals(Integer.MAX_VALUE, commissionFor(Integer.MAX_VALUE, 10_000));
    }

    @Test void everyRatePreservesNonnegativeSharesOnOneTengeRefunds() {
        for (int rate = 0; rate <= 10_000; rate++) {
            for (int amount = 1; amount <= 100; amount++) {
                int fee = commissionFor(amount, rate);
                int delta = fee - commissionFor(amount - 1, rate);
                assertTrue(fee >= 0 && fee <= amount && delta >= 0 && delta <= 1);
            }
        }
    }
}
