package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.OffsetDateTime;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/** Guests see free time and bookable masters before signing in. */
class PublicBookingApiTest extends BookingTestBase {

    @Test
    void guestsSeeSlotsMastersAndTheNextFreeTime() throws Exception {
        Salon salon = salon("Open");
        String ada = specialist(salon, "Ada");
        String ben = specialist(salon, "Ben");
        String service = service(salon, "Cut", 5000, 60, 0);
        String base = "/api/v1/public/salons/" + salon.id();
        String query = "?serviceIds=" + service;

        assertThat(ok(get(base + "/slots" + query + "&date=" + futureDate()))).isNotEmpty();
        JsonNode next = ok(get(base + "/next-slot" + query));
        OffsetDateTime first = OffsetDateTime.parse(next.get("start").asString());
        assertThat(first.toInstant()).isAfter(java.time.Instant.now());

        JsonNode masters = ok(get(base + "/specialists" + query));
        assertThat(masters).hasSize(2);
        assertThat(masters.get(0).get("name").asString()).isEqualTo("Ada");
        assertThat(masters.get(0).get("ratingAverage").isNull()).isTrue();
        assertThat(masters.get(0).get("nextSlot").isNull()).isFalse();

        jdbc.sql("DELETE FROM partner_schedule WHERE partner_id = CAST(:id AS uuid)").param("id", salon.id()).update();
        assertThat(ok(get(base + "/next-slot" + query)).get("start").isNull()).isTrue();
        assertThat(ada).isNotEqualTo(ben);
    }

    @Test
    void anotherSalonsServiceOrAHiddenSalonIsNotFound() throws Exception {
        Salon mine = salon("Mine");
        Salon other = salon("Other");
        String theirs = service(other, "Cut", 5000, 60, 0);
        String path = "/api/v1/public/salons/" + mine.id() + "/next-slot?serviceIds=" + theirs;
        mvc.perform(get(path)).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
        jdbc.sql("UPDATE partner SET active = false WHERE id = CAST(:id AS uuid)").param("id", mine.id()).update();
        mvc.perform(get(path)).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("salon_not_found"));
    }
}
