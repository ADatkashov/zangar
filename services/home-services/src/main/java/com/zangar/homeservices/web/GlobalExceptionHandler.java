package com.zangar.homeservices.web;

import com.zangar.dbrouting.domain.DomainRouting;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.converter.HttpMessageNotWritableException;
import com.zangar.homeservices.shared.SecurityEvents;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.ConstraintViolationException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.HttpRequestMethodNotSupportedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.MissingRequestHeaderException;
import org.springframework.web.bind.MissingServletRequestParameterException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

@RestControllerAdvice
public class GlobalExceptionHandler {
    private static final Logger log = LoggerFactory.getLogger(GlobalExceptionHandler.class);

    private final SecurityEvents events;
    /** Absent without routing, and in unit tests of the handler. */
    @Autowired
    private ObjectProvider<DomainRouting> routing;

    GlobalExceptionHandler(SecurityEvents events) {
        this.events = events;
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

    @ExceptionHandler(ApiException.class)
    ResponseEntity<ApiError> business(ApiException e, HttpServletRequest req) {
        if (e.status() == HttpStatus.FORBIDDEN) {
            events.record(new SecurityEvents.Event(SecurityEvents.Type.ACCESS_DENIED, null, RequestAction.of(req), null, null, e.code(), null));
        }
        return ResponseEntity.status(e.status()).body(ApiError.of(e.code(), e.getMessage()));
    }

    @ExceptionHandler({HttpMessageNotReadableException.class, MissingRequestHeaderException.class,
            MissingServletRequestParameterException.class, MethodArgumentTypeMismatchException.class,
            ConstraintViolationException.class})
    ResponseEntity<ApiError> badRequest(Exception e) {
        // Never echo the offending value: request bodies contain addresses.
        return ResponseEntity.badRequest().body(ApiError.of("validation_failed", "Request validation failed"));
    }

    @ExceptionHandler(HttpRequestMethodNotSupportedException.class)
    ResponseEntity<ApiError> method(HttpRequestMethodNotSupportedException e) {
        return ResponseEntity.status(HttpStatus.METHOD_NOT_ALLOWED).body(ApiError.of("method_not_allowed", "Method not allowed"));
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

    /** A client that closed the connection while the answer was being written is not a server error. */
    @ExceptionHandler(HttpMessageNotWritableException.class)
    ResponseEntity<ApiError> notWritable(HttpMessageNotWritableException e) {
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
            if (routing != null) {
                routing.ifAvailable(r -> r.reportFailure("fence_rejected"));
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
