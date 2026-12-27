package com.zangar.homeservices.payments.application.control;

import java.util.List;
import java.util.UUID;

/** Wire shapes of Control's settlement-ledger screens. */
public final class ControlSettlementViews {
    private ControlSettlementViews() {}

    public record SettlementEntryView(UUID id, String kind, int amountTenge, UUID partnerId, String provider, String createdAt) {}

    /** Control's payments list row: intent facts joined to its order/partner (never the consumer subject). */
    public record ControlPaymentView(UUID intentId, UUID orderId, String orderNumber, String serviceTitle,
                                     String partnerName, String status, String provider,
                                     int amountTenge, int commissionTenge, int refundedTenge,
                                     String currency, String createdAt) {}

    /** Control's per-partner settlement accrual (slots 064-065): simulated ledger legs, NOT paid-out transfers. */
    public record ControlPayoutView(UUID partnerId, String partnerName, long payableTenge, long clawbackTenge,
                                    long netTenge, long legs, String lastAt) {}

    /** One settlement leg of a partner accrual with its order number (slot 065 details). */
    public record PayoutLegView(UUID id, String kind, int amountTenge, String provider, String createdAt,
                                UUID intentId, String orderNumber) {}

    /** Simulated settlement for one intent: legs plus the net amounts they sum to (see PAYMENTS.md). */
    public record SettlementView(UUID intentId, String status, String provider, int amountTenge, int commissionTenge,
                                 int refundedTenge, int partnerPayableTenge, int platformCommissionTenge,
                                 List<SettlementEntryView> entries) {}
}
