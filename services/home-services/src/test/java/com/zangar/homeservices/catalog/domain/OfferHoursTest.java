package com.zangar.homeservices.catalog.domain;

import com.zangar.homeservices.web.ApiException;
import java.time.LocalTime;
import org.junit.jupiter.api.Test;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

class OfferHoursTest {
    @Test
    void omittedHoursUseTheExistingCatalogDefaults() {
        assertEquals(new OfferHours(LocalTime.of(9, 0), LocalTime.of(20, 0), 60),
                OfferHours.checked(null, null, null));
    }

    @Test
    void exactlyOneSlotFitsButOneMinuteLessFails() {
        LocalTime start = LocalTime.of(10, 15);
        assertEquals(new OfferHours(start, start.plusMinutes(45), 45),
                OfferHours.checked(start, start.plusMinutes(45), 45));
        ApiException error = assertThrows(ApiException.class,
                () -> OfferHours.checked(start, start.plusMinutes(44), 45));
        assertEquals("invalid_hours", error.code());
        assertEquals(422, error.status().value());
    }
}
