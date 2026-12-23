package com.zangar.homeservices.control;

import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;

/** Shared request validation for Control list endpoints: bounded pages, bounded search text, no unbounded reads. */
final class ControlQuery {
    private ControlQuery() {}

    static ApiException invalid(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", message);
    }

    static void page(int limit, int offset, int maxLimit) {
        if (limit < 1 || limit > maxLimit || offset < 0 || offset > 100_000) {
            throw invalid("Invalid page parameters");
        }
    }

    static String text(String q) {
        String t = q == null ? "" : q.strip();
        if (t.length() > 120) {
            throw invalid("Search text is too long");
        }
        return t;
    }

    /** Blank optional text is stored as NULL (the localisation columns reject empty strings). */
    static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }
}
