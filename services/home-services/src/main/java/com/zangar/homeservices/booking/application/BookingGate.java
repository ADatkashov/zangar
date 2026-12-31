package com.zangar.homeservices.booking.application;

/** A rule that may refuse a new order of a customer. Implemented by the trust module. */
public interface BookingGate {
    /** Call in the transaction that creates the order; throws {@code booking_limit_reached}. */
    void requireAllowed(String consumer);

    /** Call after a refusal, outside the rolled back transaction. */
    void refused(String consumer);
}
