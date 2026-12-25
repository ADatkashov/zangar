package com.zangar.homeservices.booking.domain;

import java.util.UUID;

/** Port: a job cannot be completed while the customer has not decided on a proposed price. Implemented by the jobs module. */
public interface OpenEstimates {
    boolean hasOpenEstimate(UUID bookingId);
}
