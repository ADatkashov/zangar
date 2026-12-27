package com.zangar.homeservices.payments.domain;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/** Finance report: cohorts by capture day. All successful reversals through the report snapshot are included. */
public final class FinanceStatement {
    private FinanceStatement() {}

    public record Order(UUID intentId, UUID orderId, String orderNumber, UUID partnerId, String partnerName,
                 OffsetDateTime capturedAt, String status, int model, Integer bps, int amountTenge,
                 int refundedTenge, long commissionTenge, long payableTenge, long adjustmentTenge,
                 long discrepancyTenge, String provider, Long transferredTenge, Integer acquiringTenge,
                 long outstandingTenge, long debtTenge) {}

    public record Totals(long gmvTenge, long retainedTenge, long refundsTenge, long commissionTenge, long payableTenge) {
        /** Adds money paid straight to businesses: it counts in turnover, never in commission or payable. */
        public Totals plusDirect(long received, long returned) {
            return new Totals(gmvTenge+received, retainedTenge+received-returned, refundsTenge+returned,
                    commissionTenge, payableTenge);
        }
    }

    public record View(long gmvTenge, long refundsTenge, long commissionTenge, long payableTenge,
                Long transferredTenge, Long acquiringTenge, BigDecimal effectiveBps,
                long discrepancies, long outstandingTenge, long debtTenge, List<Order> orders, List<CommissionRule.Terms> currentTerms,
                long directReceivedTenge) {}

    /** {@code online} are the captured provider payments, {@code direct} the confirmed direct ones. */
    public static View of(List<Order> online, List<Order> direct, List<CommissionRule.Terms> currentTerms) {
        long gross = 0, refunds = 0, fees = 0, payable = 0, differences = 0;
        long directReceived = direct.stream().mapToLong(o -> o.amountTenge() - o.refundedTenge()).sum();
        gross += direct.stream().mapToLong(Order::amountTenge).sum();
        refunds += direct.stream().mapToLong(Order::refundedTenge).sum();
        long outstanding = 0, debt = 0, paid = 0, acquiring = 0;
        boolean anyTransfer = false, feesComplete = !online.isEmpty();
        for (Order row : online) {
            outstanding = Math.addExact(outstanding,row.outstandingTenge());
            debt = Math.addExact(debt,row.debtTenge());
            if (row.transferredTenge() != null && !"mock".equals(row.provider())) {
                paid = Math.addExact(paid,row.transferredTenge());
                anyTransfer = true;
            }
            if (row.acquiringTenge() == null || "mock".equals(row.provider())) feesComplete = false;
            else acquiring = Math.addExact(acquiring,row.acquiringTenge());
            gross = Math.addExact(gross, row.amountTenge());
            refunds = Math.addExact(refunds, row.refundedTenge());
            fees = Math.addExact(fees, row.commissionTenge());
            payable = Math.addExact(payable, row.payableTenge());
            if (row.discrepancyTenge() != 0) differences++;
        }
        var rate = gross == refunds ? null : BigDecimal.valueOf(fees).movePointRight(4)
                .divide(BigDecimal.valueOf(gross-refunds), 2, RoundingMode.HALF_UP);
        return new View(gross,refunds,fees,payable,anyTransfer ? paid : null,feesComplete ? acquiring : null,
                rate,differences,outstanding,debt,merged(online, direct),currentTerms, directReceived);
    }

    private static List<Order> merged(List<Order> online, List<Order> direct) {
        if (direct.isEmpty()) return online;
        var all = new java.util.ArrayList<>(online);
        all.addAll(direct);
        all.sort(java.util.Comparator.comparing(Order::capturedAt).reversed().thenComparing(Order::intentId));
        return all;
    }
}
