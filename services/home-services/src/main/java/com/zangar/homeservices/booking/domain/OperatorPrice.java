package com.zangar.homeservices.booking.domain;

import java.util.UUID;

/** The price records of an order an operator decides; implemented by the module that owns estimates. */
public interface OperatorPrice {
    /** Makes {@code amountTenge} the whole agreed amount: earlier open and approved prices no longer count. */
    void set(UUID bookingId, int amountTenge);

    /** What the customer has agreed to pay before discounts; null while a price without a fixed one awaits approval. */
    Integer agreed(UUID bookingId);

    /** Closes a price still waiting for the customer. */
    void withdrawOpen(UUID bookingId);
}
