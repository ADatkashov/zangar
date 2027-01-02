package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.nio.charset.StandardCharsets;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

/** A specialist's hours and breaks narrow the free time, never strand a booking, and carry the salon's city. */
class SpecialistScheduleApiTest extends BookingTestBase {

    private MockHttpServletRequestBuilder save(Salon salon, String master, String from, String to, String breaks) {
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            days.append(weekday == 1 ? "" : ",")
                    .append("{\"weekday\":" + weekday + ",\"startTime\":\"" + from + "\",\"endTime\":\"" + to + "\"}");
        }
        return put("/api/v1/partner/specialists/" + master + "/schedule").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"days\":[" + days + "],\"breaks\":[" + breaks + "]}");
    }

    private String lunch() {
        return "{\"weekday\":" + futureDate().getDayOfWeek().getValue() + ",\"startTime\":\"13:00\",\"endTime\":\"14:00\"}";
    }

    private boolean free(String service, String master, String time) throws Exception {
        JsonNode slots = ok(get("/api/v1/catalog/services/" + service + "/slots?date=" + futureDate()
                + "&specialistId=" + master).with(as("client-9", "consumer")));
        var wanted = OffsetDateTime.parse(slot(time)).toInstant();
        return slots.valueStream()
                .filter(s -> OffsetDateTime.parse(s.get("start").asString()).toInstant().equals(wanted))
                .findFirst().orElseThrow().get("available").asBoolean();
    }

    @Test
    void ownHoursAndBreaksNarrowTheSlots() throws Exception {
        Salon salon = salon("Hours");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        jdbc.sql("UPDATE specialist SET subject = 'pro-hours' WHERE id = CAST(:id AS uuid)").param("id", master).update();

        mvc.perform(save(salon, master, "12:00", "16:00", lunch())).andExpect(status().isNoContent());

        assertThat(free(service, master, "10:00")).isFalse();
        assertThat(free(service, master, "12:00")).isTrue();
        assertThat(free(service, master, "13:00")).isFalse();
        assertThat(free(service, master, "15:00")).isTrue();
        mvc.perform(booking("client-1", bookingJson(service, master, slot("13:00")))).andExpect(status().isConflict());
        assertThat(ok(get("/api/v1/pro/schedule").with(as("pro-hours", "pro"))).get("breaks")).hasSize(1);
        mvc.perform(save(salon, master, "16:00", "12:00", "")).andExpect(status().isBadRequest());
        mvc.perform(save(salon("Else"), master, "10:00", "18:00", "")).andExpect(status().isNotFound());
    }

    @Test
    void aChangeThatWouldStrandABookingIsRefused() throws Exception {
        Salon salon = salon("Stranded");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        book("client-1", service, master, slot("17:00"));
        book("client-2", service, null, slot("13:00"));

        mvc.perform(save(salon, master, "10:00", "16:00", "")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("schedule_conflicts_bookings"));
        mvc.perform(save(salon, master, "10:00", "19:00", lunch())).andExpect(status().isConflict());
        assertThat(jdbc.sql("SELECT count(*) FROM specialist_schedule").query(Long.class).single()).isZero();
        specialist(salon, "Ben");
        mvc.perform(save(salon, master, "10:00", "19:00", lunch())).andExpect(status().isNoContent());
    }

    @Test
    void rowsCarryTheSalonCityAndKeepItWhenTheSalonMoves() throws Exception {
        Salon salon = salon("City");
        jdbc.sql("UPDATE partner SET city = 'astana' WHERE id = CAST(:id AS uuid)").param("id", salon.id()).update();
        String master = specialist(salon, "Ada");
        mvc.perform(save(salon, master, "10:00", "18:00", lunch())).andExpect(status().isNoContent());
        jdbc.sql("UPDATE partner SET city = 'shymkent' WHERE id = CAST(:id AS uuid)").param("id", salon.id()).update();

        UUID astana = UUID.nameUUIDFromBytes("zangar:city:astana".getBytes(StandardCharsets.UTF_8));
        for (String table : new String[] {"specialist_schedule", "specialist_break"}) {
            assertThat(jdbc.sql("SELECT DISTINCT city_id FROM " + table).query(UUID.class).list()).containsExactly(astana);
            assertThat(jdbc.sql("SELECT count(*) FROM city_key_report() WHERE table_name = :t AND total > 0")
                    .param("t", table).query(Long.class).single()).isOne();
        }
    }
}
