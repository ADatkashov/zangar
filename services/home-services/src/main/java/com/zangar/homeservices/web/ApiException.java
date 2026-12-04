package com.zangar.homeservices.web;

import org.springframework.http.HttpStatus;

/** Business error with a stable machine-readable code. The message must never contain personal data. */
public class ApiException extends RuntimeException {
    private final HttpStatus status;
    private final String code;

    public ApiException(HttpStatus status, String code, String message) {
        super(message);
        this.status = status;
        this.code = code;
    }

    public HttpStatus status() { return status; }
    public String code() { return code; }
}
