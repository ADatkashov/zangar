package com.zangar.homeservices.payments;

import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;

final class PaymentErrors {
    private PaymentErrors() {}

    static ApiException notFound(String code, String message) {
        return new ApiException(HttpStatus.NOT_FOUND, code, message);
    }

    static ApiException invalidState(String message) {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", message);
    }
}
