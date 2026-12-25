package com.zangar.beauty.appointment.infrastructure;

/** Upper bound of the appointment and review lists, which have no paging in the API contract. */
final class ListLimits {
    static final int MAX_ROWS = 200;

    private ListLimits() {}
}
