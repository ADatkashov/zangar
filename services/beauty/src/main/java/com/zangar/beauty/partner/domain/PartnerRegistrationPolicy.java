package com.zangar.beauty.partner.domain;

import com.zangar.beauty.web.ApiException;
import java.math.BigDecimal;
import java.time.ZoneId;
import org.springframework.http.HttpStatus;

/** Location and timezone rules applied when a salon tenant is registered. */
public final class PartnerRegistrationPolicy {
    private PartnerRegistrationPolicy() {}

    public static void requireCompleteLocation(BigDecimal latitude, BigDecimal longitude) {
        if ((latitude == null) != (longitude == null)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_partner_location", "Latitude and longitude go together");
        }
    }

    public static String timezoneOrDefault(String requested) {
        String timezone = requested == null || requested.isBlank() ? "Asia/Almaty" : requested.strip();
        try {
            ZoneId.of(timezone);
        } catch (RuntimeException e) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_timezone", "Unknown timezone");
        }
        return timezone;
    }
}
