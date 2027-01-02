package com.zangar.homeservices.payments.domain;

import java.util.UUID;

/** Everything paid for the order was returned. Published inside the refund transaction. */
public record OrderRefunded(UUID orderId) {}
