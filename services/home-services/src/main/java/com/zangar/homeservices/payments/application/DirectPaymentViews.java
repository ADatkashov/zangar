package com.zangar.homeservices.payments.application;

import java.util.List;
import java.util.UUID;

/** Read models of the direct payment screens that several roles share. */
public final class DirectPaymentViews {
    private DirectPaymentViews() {}

    public record MethodOption(String kind, String instructions) {}

    public record HistoryEntry(String type, String at, String actorRole, Integer amountTenge, String reason) {}

    public record ReturnView(UUID id, UUID intentId, UUID orderId, String orderNumber, int amountTenge, String reason, String state,
                             String method, String requestedByRole, String createdAt, String sentAt, String closedAt,
                             String closedByRole, String closeNote, UUID disputeId) {}

    /** A return as Control's finance lists it: no customer identity; a requester is named only when an operator. */
    public record ControlReturn(UUID id, UUID intentId, UUID orderId, String orderNumber, int amountTenge, String reason, String state,
                                String method, String requestedByRole, String createdAt, String sentAt, String closedAt,
                                String closedByRole, String closeNote, UUID disputeId, String partnerName, String serviceTitle,
                                String requestedByName) {}

    public record Page(long total, long totalAmountTenge, List<ControlReturn> items) {}

    public record OrderPayment(String mode, UUID orderId, Integer amountTenge, boolean payable, boolean canConfirm, List<String> methods,
                        IntentView payment, List<ReturnView> returns, List<HistoryEntry> history, Integer grossTenge, int discountTenge, String promoCode) {}
}
