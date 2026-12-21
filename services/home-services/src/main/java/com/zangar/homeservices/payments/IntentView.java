package com.zangar.homeservices.payments;

import java.util.UUID;

public record IntentView(UUID id, UUID orderId, String orderNumber, String status, int amountTenge,
                         int commissionTenge, int refundedTenge, String provider, String currency, String createdAt) {}
