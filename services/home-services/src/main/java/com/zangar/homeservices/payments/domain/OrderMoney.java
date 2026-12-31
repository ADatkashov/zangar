package com.zangar.homeservices.payments.domain;

import java.util.UUID;

/** The server-side money facts of one order. Clients never supply an amount. */
public record OrderMoney(UUID orderId, String orderNumber, String consumer, UUID partnerId, String partnerName, UUID specialistId,
                  String status, boolean confirmed, Integer amount, boolean paid, int discount, String promoCode,
                  boolean promoCodes) {

    /** The agreed order value before the discount; {@code amount} is what the customer pays. */
    public Integer gross() {
        return amount == null ? null : amount + discount;
    }

    /** {@code null} when the order can be paid now. */
    public String blockedReason() {
        if (paid) return "already_paid";
        if (!"completed".equals(status) || !confirmed) return "completion_not_confirmed";
        return amount == null || amount <= 0 ? "no_amount" : null;
    }

    public void requirePayable() {
        String reason = blockedReason();
        if (reason == null) return;
        throw PaymentErrors.invalidState(switch (reason) {
            case "already_paid" -> "Order already paid";
            case "no_amount" -> "Order has no payable amount";
            default -> "Completion must be confirmed before payment";
        });
    }
}
