package com.zangar.homeservices.booking.domain;

import java.util.UUID;

/**
 * An order was cancelled or declined. Published inside the closing transaction, so a synchronous listener's changes
 * commit or roll back together with the status.
 */
public record OrderClosed(UUID orderId) {}
