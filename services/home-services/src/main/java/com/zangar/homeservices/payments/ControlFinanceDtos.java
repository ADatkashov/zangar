package com.zangar.homeservices.payments;

import java.util.List;
import java.util.UUID;

/** Wire shapes of the Control finance screens 061-066. Amounts are integer tenge; the consumer identity is never part of a list row. */
final class ControlFinanceDtos {
    private ControlFinanceDtos() {}

    record PaymentRow(UUID intentId, UUID orderId, String orderNumber, String serviceTitle, UUID partnerId, String partnerName,
                      String status, String provider, int amountTenge, int commissionTenge, int refundedTenge, String currency,
                      String createdAt) {}

    record StatusCount(String status, long count) {}

    /** Totals over EVERY row matching the filters (not only the page). Captured = succeeded, partially refunded and refunded payments. */
    record PaymentSummary(long payments, long capturedTenge, long commissionTenge, long refundedTenge, List<StatusCount> byStatus) {}

    record PaymentPage(long total, PaymentSummary summary, List<PaymentRow> items) {}

    record TimelineEvent(String type, String createdAt, Integer amountTenge, String actor, String reason) {}

    record Leg(UUID id, String kind, int amountTenge, UUID partnerId, String provider, String createdAt) {}

    /** One payment with its order context, settlement and event timeline (062). {@code clientSubject} links to the client card. */
    record PaymentDetail(PaymentRow payment, String clientSubject, String providerRef, int partnerPayableTenge,
                         int platformCommissionTenge, int refundableTenge, List<Leg> settlement, List<TimelineEvent> timeline,
                         List<RefundRow> refunds) {}

    record RefundRow(UUID eventId, UUID intentId, String orderNumber, String serviceTitle, String partnerName, String provider,
                     String paymentStatus, int amountTenge, String actorSubject, String actorName, String reason, String createdAt) {}

    record RefundPage(long total, long refundedTenge, List<RefundRow> items) {}

    /** Per-partner accrual from the settlement ledger. Not a bank transfer: the service stores no paid-out state (see PAYMENTS.md). */
    record PayoutRow(UUID partnerId, String partnerName, long payableTenge, long clawbackTenge, long netTenge, long legs, String lastAt) {}

    record PayoutPage(long total, long payableTenge, long clawbackTenge, long netTenge, List<PayoutRow> items) {}

    record PayoutLeg(UUID id, String kind, int amountTenge, String provider, String createdAt, UUID intentId, String orderNumber) {}

    record PayoutDetail(PayoutRow partner, long legsTotal, List<PayoutLeg> legs) {}
}
