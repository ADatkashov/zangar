package com.zangar.homeservices.verification.domain;

import com.zangar.homeservices.web.ApiException;
import java.time.Instant;
import java.util.Map;
import java.util.Set;
import org.springframework.http.HttpStatus;

/** Lifecycle and input rules of a verification request, and the errors it answers with. */
public final class VerificationRules {
    public static final int MAX_DOCUMENTS = 10;
    private static final Map<String, Set<String>> TYPES = Map.of(
            "company", Set.of("BUSINESS_REGISTRATION", "LICENSE"),
            "specialist", Set.of("IDENTITY", "QUALIFICATION"));
    private static final Set<String> STATUSES =
            Set.of("DRAFT", "SUBMITTED", "IN_REVIEW", "APPROVED", "REJECTED", "REVOKED", "EXPIRED", "CANCELLED");

    private VerificationRules() {}

    public static void requireType(String subjectType, String type) {
        if (type == null || !TYPES.getOrDefault(subjectType, Set.of()).contains(type)) {
            throw invalid("invalid_type", "This verification type is unavailable");
        }
    }

    /** Null or blank means "any". */
    public static String statusFilter(String status) {
        return filter(status, STATUSES);
    }

    public static String subjectFilter(String subjectType) {
        return filter(subjectType, TYPES.keySet());
    }

    public static String typeFilter(String type) {
        return filter(type, Set.of("BUSINESS_REGISTRATION", "LICENSE", "IDENTITY", "QUALIFICATION"));
    }

    private static String filter(String value, Set<String> allowed) {
        if (value == null || value.isBlank()) return null;
        if (!allowed.contains(value)) throw invalid("validation_failed", "Unknown filter value");
        return value;
    }

    public static void requireStatus(String status, String allowed) {
        if (!allowed.equals(status)) throw conflict("invalid_transition", "This action is unavailable for the current status");
    }

    public static String requireReason(String reason) {
        if (reason == null || reason.isBlank()) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "reason_required", "A reason is required");
        }
        return reason.strip();
    }

    public static void requireFuture(Instant expiresAt, Instant now) {
        if (expiresAt != null && !expiresAt.isAfter(now)) throw invalid("invalid_expiry", "The expiry date must be in the future");
    }

    public static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "verification_not_found", "Verification request not found");
    }

    public static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, code, message);
    }

    public static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }
}
