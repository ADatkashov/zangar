package com.zangar.beauty.web;

import java.sql.SQLException;
import java.util.Map;
import java.util.Optional;
import org.springframework.http.HttpStatus;

/** Names the business rule behind a violated database constraint; unknown constraints are not guessed at. */
final class IntegrityViolations {
    private static final Map<String, ApiException> BY_CONSTRAINT = Map.of(
            "ex_specialist_live_interval", conflict("slot_taken", "The slot is no longer available"),
            "ex_consumer_live_interval", conflict("consumer_time_conflict", "You already have a booking at this time"),
            "uq_appointment_idempotency", conflict("idempotency_conflict", "The same request is already being processed"),
            "partner_member_pkey", conflict("partner_member_exists", "Partner member already exists"),
            "specialist_subject_key", conflict("already_linked", "This account is already linked to a specialist"),
            "uq_specialist_invite_open", conflict("invite_conflict", "Another invite was just issued"),
            "review_appointment_id_key", conflict("review_exists", "A review already exists for this appointment"));

    private IntegrityViolations() {}

    static Optional<ApiException> describe(Throwable cause) {
        if (!(cause instanceof SQLException sql) || sql.getSQLState() == null || !sql.getSQLState().startsWith("23")) {
            return Optional.empty();
        }
        String message = String.valueOf(sql.getMessage());
        return BY_CONSTRAINT.entrySet().stream()
                .filter(rule -> message.contains("\"" + rule.getKey() + "\""))
                .map(Map.Entry::getValue)
                .findFirst();
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }
}
