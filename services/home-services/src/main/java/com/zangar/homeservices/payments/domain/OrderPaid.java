package com.zangar.homeservices.payments.domain;

import java.util.UUID;

/** Published inside the payment transaction when an order's payment has succeeded. Anything that must not be able to
 * fail the payment listens with AFTER_COMMIT; spending the order's promo discount is part of the payment and does not. */
public record OrderPaid(UUID orderId) {}
