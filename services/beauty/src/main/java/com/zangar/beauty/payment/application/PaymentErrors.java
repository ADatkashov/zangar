package com.zangar.beauty.payment.application;

import com.zangar.beauty.web.ApiException;
import org.springframework.http.HttpStatus;

/** A foreign appointment looks exactly like a missing one. */
final class PaymentErrors {
    private PaymentErrors() {}

    static ApiException appointmentNotFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found");
    }
}
