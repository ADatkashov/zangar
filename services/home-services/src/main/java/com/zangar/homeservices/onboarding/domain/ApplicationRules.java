package com.zangar.homeservices.onboarding.domain;

import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;

/** Lifecycle and data rules of a business application, and the errors it answers with. */
public final class ApplicationRules {
    private ApplicationRules() {}

    public static void requireStatus(String status, String allowed) {
        if (!allowed.equals(status)) throw conflict("invalid_transition", "This action is unavailable for the current status");
    }

    public static void requireCompany(String registrationNumber, String sector, String offeredSector) {
        if (!RegistrationNumber.valid(registrationNumber)) {
            throw invalid("invalid_registration_number", "Check the company identifier");
        }
        if (!offeredSector.equals(sector)) throw invalid("invalid_sector", "This sector is unavailable");
    }

    public static String requireLogo(String key) {
        if (key == null) throw notFound();
        return key;
    }

    public static String optional(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }

    public static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "application_not_found", "Application not found");
    }

    public static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, code, message);
    }

    public static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }
}
