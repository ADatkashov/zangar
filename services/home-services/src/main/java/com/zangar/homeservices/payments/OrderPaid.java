package com.zangar.homeservices.payments;

import java.util.UUID;

/** Published inside the payment transaction when an order's payment has succeeded. Listen with AFTER_COMMIT only. */
public record OrderPaid(UUID orderId) {}
