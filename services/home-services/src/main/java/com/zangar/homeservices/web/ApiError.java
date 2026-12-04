package com.zangar.homeservices.web;

import java.time.Instant;

/** Unified API error body shared by all error paths (handlers, 401, 403). */
public record ApiError(String code, String message, String correlationId, Instant timestamp) {
    public static ApiError of(String code, String message) {
        return new ApiError(code, message, CorrelationIdFilter.current(), Instant.now());
    }
}
