package com.zangar.beauty.catalog.domain;

import com.zangar.beauty.web.ApiException;
import org.springframework.http.HttpStatus;

/** City slug rule of the catalog. */
public final class Cities {
    private static final String CITY = "[a-z][a-z-]{1,39}";

    private Cities() {}

    public static String orDefault(String city) {
        if (city == null || city.isBlank()) return "almaty";
        if (!city.matches(CITY)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid city");
        }
        return city;
    }
}
