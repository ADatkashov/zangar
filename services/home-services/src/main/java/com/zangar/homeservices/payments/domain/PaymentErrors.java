package com.zangar.homeservices.payments.domain;

import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;

public final class PaymentErrors {
    private PaymentErrors() {}

    public static ApiException notFound(String code, String message) {
        return new ApiException(HttpStatus.NOT_FOUND, code, message);
    }

    public static ApiException invalidState(String message) {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", message);
    }
}
