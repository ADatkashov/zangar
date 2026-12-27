package com.zangar.homeservices.home.application;

import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import org.springframework.http.HttpStatus;

/** Checks shared by the Home management use cases. */
final class HomeAdminRules {
    private HomeAdminRules() {}

    static void window(OffsetDateTime from, OffsetDateTime to) {
        if (from != null && to != null && !to.isAfter(from)) throw invalid("The publication period is invalid");
    }

    /** Three translations or none; a blank one counts as absent. */
    static String[] texts(String ru, String kk, String en) {
        String[] t = {blankToNull(ru), blankToNull(kk), blankToNull(en)};
        if ((t[0] == null) != (t[1] == null) || (t[0] == null) != (t[2] == null)) throw invalid("Fill the text in all three languages or none");
        return t;
    }

    private static String blankToNull(String s) {
        return s == null || s.isBlank() ? null : s.strip();
    }

    static ApiException invalid(String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", message);
    }
}
