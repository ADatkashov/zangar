package com.zangar.homeservices.payments.application;

import java.util.UUID;

/** One payment as the apps see it. {@code amountTenge} is what is paid, after {@code discountTenge}. {@code commissionTenge} is partner economics and is always 0 here. */
public record IntentView(UUID id, UUID orderId, String orderNumber, String status, int amountTenge,
                         int commissionTenge, int refundedTenge, String provider, String currency, String createdAt,
                         String mode, String method, String instructions, String claimedAt, String confirmedAt,
                         String confirmedByRole, String rejectedAt, String rejectionReason, String partnerName,
                         int openReturns, int discountTenge, String promoCode) {}
