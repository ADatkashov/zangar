package com.zangar.beauty;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/** Guests are limited by address and booking writes by account. */
class RateLimitApiTest extends BookingTestBase {
    @DynamicPropertySource
    static void limits(DynamicPropertyRegistry r) {
        r.add("zangar.rate-limit.public-reads-per-minute", () -> "3");
        r.add("zangar.rate-limit.booking-writes-per-minute", () -> "2");
    }

    @Test
    void tooManyPublicReadsFromOneAddressAreRefused() throws Exception {
        for (int i = 0; i < 3; i++) {
            mvc.perform(get("/api/v1/public/categories").header("X-Forwarded-For", "spoofed, 203.0.113.7"))
                    .andExpect(status().isOk());
        }
        // The entry a caller prepends is ignored: only the address our proxy appended counts.
        mvc.perform(get("/api/v1/public/categories").header("X-Forwarded-For", "other, 203.0.113.7"))
                .andExpect(status().isTooManyRequests()).andExpect(header().exists("Retry-After"))
                .andExpect(jsonPath("$.code").value("rate_limited"));
        mvc.perform(get("/api/v1/public/categories").header("X-Forwarded-For", "203.0.113.8"))
                .andExpect(status().isOk());
    }

    @Test
    void bookingWritesAreLimitedPerAccount() throws Exception {
        Salon salon = salon("Flood");
        String service = service(salon, "Cut", 5000, 60, 0);
        specialist(salon, "Ada");
        book("client-1", service, null, slot("10:00"));
        book("client-1", service, null, slot("12:00"));
        mvc.perform(booking("client-1", bookingJson(service, null, slot("14:00"))))
                .andExpect(status().isTooManyRequests());
        book("client-2", service, null, slot("14:00"));
    }
}
