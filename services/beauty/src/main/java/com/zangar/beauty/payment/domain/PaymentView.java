package com.zangar.beauty.payment.domain;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

/**
 * Direct payment of a visit. A confirmation is the salon's statement, never a bank verification.
 * Status: not_selected, created, processing (claimed), succeeded (confirmed), disputed (rejected).
 */
public record PaymentView(
        UUID appointmentId,
        String status,
        String method,
        int amountTenge,
        int commissionTenge,
        String currency,
        String priceType,
        /** The salon's final amount for a "from" price, before any discount; null until it proposes one. */
        Integer finalPriceTenge,
        /** {@code proposed}, {@code accepted} or {@code declined}: the client's answer to the latest proposal. */
        String finalPriceStatus,
        /** The last amount the client accepted, which is what is due before any discount; null until then. */
        Integer agreedPriceTenge,
        OffsetDateTime claimedAt,
        OffsetDateTime confirmedAt,
        OffsetDateTime rejectedAt,
        String rejectionReason,
        List<Entry> history) {

    public record Entry(String action, String actorRole, String method, int amountTenge, String reason, OffsetDateTime at) {}
}
