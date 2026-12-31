package com.zangar.homeservices.booking.domain;

import java.util.UUID;

/** The agreed value of an open order changed (an estimate was approved). Published inside that transaction. */
public record OrderPriceChanged(UUID orderId) {}
