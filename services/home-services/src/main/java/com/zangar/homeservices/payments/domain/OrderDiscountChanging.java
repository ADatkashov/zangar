package com.zangar.homeservices.payments.domain;

import java.util.UUID;

/** The order's discount is about to change: an open payment for the old amount must not survive. Published under the order lock. */
public record OrderDiscountChanging(UUID orderId) {}
