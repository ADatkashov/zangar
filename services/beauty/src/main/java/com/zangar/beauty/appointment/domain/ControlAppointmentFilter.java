package com.zangar.beauty.appointment.domain;

import java.time.LocalDate;
import java.util.UUID;

/** Optional filters of the Control registry; from and to are salon-local visit dates, both inclusive. */
public record ControlAppointmentFilter(UUID partnerId, String status, String city, LocalDate from, LocalDate to) {
    public ControlAppointmentFilter withStatus(String checked) {
        return new ControlAppointmentFilter(partnerId, checked, city, from, to);
    }
}
