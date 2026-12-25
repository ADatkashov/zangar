package com.zangar.homeservices.payments.domain;

import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;

class FinanceStatementTest {
    private static FinanceStatement.Order order(int day, String provider, int amount, int refunded, long commission,
                                                long payable, Long transferred, Integer acquiring) {
        return new FinanceStatement.Order(UUID.randomUUID(), UUID.randomUUID(), "N", UUID.randomUUID(), "Partner",
                OffsetDateTime.parse("2026-01-0" + day + "T00:00:00Z"), "succeeded", 2, 1000, amount, refunded,
                commission, payable, 0, 0, provider, transferred, acquiring, payable, 0);
    }

    @Test void directMoneyCountsInTurnoverButNeverInCommissionOrPayable() {
        var online = order(1, "psp", 10_000, 0, 1_000, 9_000, 9_000L, 100);
        var direct = order(2, "direct", 5_000, 1_000, 0, 0, null, null);
        var view = FinanceStatement.of(List.of(online), List.of(direct), List.of());
        assertEquals(15_000, view.gmvTenge());
        assertEquals(1_000, view.refundsTenge());
        assertEquals(1_000, view.commissionTenge());
        assertEquals(9_000, view.payableTenge());
        assertEquals(4_000, view.directReceivedTenge());
        assertEquals(9_000L, view.transferredTenge());
        assertEquals(100L, view.acquiringTenge());
        assertEquals(new BigDecimal("714.29"), view.effectiveBps());
        assertEquals(List.of(direct, online), view.orders());
    }

    @Test void simulatedProviderHasNoTransfersOrFeesAndEmptyTurnoverHasNoRate() {
        var view = FinanceStatement.of(List.of(order(1, "mock", 100, 100, 0, 0, 50L, 1)), List.of(), List.of());
        assertNull(view.transferredTenge());
        assertNull(view.acquiringTenge());
        assertNull(view.effectiveBps());
    }

    @Test void settlementLegsNetPayableAndCommission() {
        record Leg(String kind, int amount) {}
        var net = SettlementNet.of(List.of(new Leg("partner_payable", 900), new Leg("platform_commission", 100),
                new Leg("partner_clawback", 90), new Leg("commission_reversal", 10), new Leg("other", 5)), Leg::kind, Leg::amount);
        assertEquals(new SettlementNet(810, 90), net);
    }
}
