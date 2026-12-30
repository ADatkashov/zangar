package com.zangar.beauty.web;

import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.HttpMediaTypeNotSupportedException;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.bind.MissingRequestHeaderException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.method.annotation.HandlerMethodValidationException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

@RestControllerAdvice
public class GlobalExceptionHandler {
    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

    private final ObjectProvider<com.zangar.dbrouting.domain.DomainRouting> routing;

    /** Without routing there is no registry to read again. */
    GlobalExceptionHandler() {
        this(null);
    }

    @Autowired
    GlobalExceptionHandler(ObjectProvider<com.zangar.dbrouting.domain.DomainRouting> routing) {
        this.routing = routing;
    }

    @ExceptionHandler(ApiException.class)
    ResponseEntity<ApiError> business(ApiException e) {
        return ResponseEntity.status(e.status()).body(ApiError.of(e.code(), e.getMessage()));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    ResponseEntity<ApiError> validation(MethodArgumentNotValidException e) {
        return ResponseEntity.badRequest().body(ApiError.of("validation_failed", "Request validation failed"));
    }

    @ExceptionHandler(NoResourceFoundException.class)
    ResponseEntity<ApiError> notFound(NoResourceFoundException e) {
        return ResponseEntity.status(HttpStatus.NOT_FOUND).body(ApiError.of("not_found", "Resource not found"));
    }

    @ExceptionHandler(AccessDeniedException.class)
    ResponseEntity<ApiError> denied(AccessDeniedException e) {
        throw e; // let the security layer produce the unified 403
    }

    @ExceptionHandler({org.springframework.jdbc.CannotGetJdbcConnectionException.class,
            org.springframework.transaction.CannotCreateTransactionException.class,
            com.zangar.dbrouting.RoutingException.class})
    ResponseEntity<ApiError> databaseUnavailable() {
        // Refuse the request without retrying a write or exposing driver details.
        log.atWarn().addKeyValue("event_type", "request_failed").addKeyValue("error_code", "database_unavailable")
                .log("Database connection or transaction unavailable");
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE)
                .body(ApiError.of("database_unavailable", "Database temporarily unavailable"));
    }

    @ExceptionHandler(DataIntegrityViolationException.class)
    ResponseEntity<ApiError> integrity(DataIntegrityViolationException e) {
        return IntegrityViolations.describe(e.getMostSpecificCause()).map(this::business).orElseGet(() -> unexpected(e));
    }

    @ExceptionHandler(MethodArgumentTypeMismatchException.class)
    ResponseEntity<ApiError> mistyped(MethodArgumentTypeMismatchException e) {
        return ResponseEntity.badRequest().body(ApiError.of("validation_failed", "Request validation failed"));
    }

    /** Malformed requests are the caller's fault, never a 500. */
    @ExceptionHandler({HttpMessageNotReadableException.class, MissingServletRequestParameterException.class,
            MissingRequestHeaderException.class, HandlerMethodValidationException.class})
    ResponseEntity<ApiError> malformed() {
        return ResponseEntity.badRequest().body(ApiError.of("validation_failed", "Request validation failed"));
    }

    @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
    ResponseEntity<ApiError> method() {
        return ResponseEntity.status(HttpStatus.METHOD_NOT_ALLOWED)
                .body(ApiError.of("method_not_allowed", "Method not allowed"));
    }

    @ExceptionHandler(HttpMediaTypeNotSupportedException.class)
    ResponseEntity<ApiError> mediaType() {
        return ResponseEntity.status(HttpStatus.UNSUPPORTED_MEDIA_TYPE)
                .body(ApiError.of("unsupported_media_type", "Send JSON"));
    }

    /** A client that closed the connection while the answer was being written is not a server error. */
    @ExceptionHandler(org.springframework.http.converter.HttpMessageNotWritableException.class)
    ResponseEntity<ApiError> notWritable(org.springframework.http.converter.HttpMessageNotWritableException e) {
        if (e.getMostSpecificCause() instanceof java.io.IOException) {
            log.debug("Client went away before the response was written");
            return null; // there is nobody left to answer
        }
        return unexpected(e);
    }

    @ExceptionHandler(Exception.class)
    ResponseEntity<ApiError> unexpected(Exception e) {
        // A city being moved between shards, or no longer on this one: its rows refuse writes.
        if (com.zangar.dbrouting.routing.RoutedExecutor.fenceRejected(e)) {
            // The cached route may be the reason: read the registry again for the next request.
            if (routing != null) {
                routing.ifAvailable(r -> {
                    r.reportFailure("fence_rejected");
                    r.invalidate();
                });
            }
            return databaseUnavailable();
        }
        // Exception messages and causes can contain SQL arguments or personal data.
        log.atError().addKeyValue("event_type", "request_failed").addKeyValue("error_code", "internal_error")
                .log("Unhandled error: {}", e.getClass().getSimpleName());
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(ApiError.of("internal_error", "Unexpected error"));
    }
}
