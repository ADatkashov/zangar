package com.zangar.homeservices.booking.domain;

import java.util.UUID;

/** Port: a job cannot be completed while the customer has not agreed on its price. Implemented by the jobs module. */
public interface OpenEstimates {
    boolean hasOpenEstimate(UUID bookingId);

    /** The order has no fixed price and no approved estimate: completed like that, it could never be paid. */
    boolean awaitsEstimate(UUID bookingId);
}
