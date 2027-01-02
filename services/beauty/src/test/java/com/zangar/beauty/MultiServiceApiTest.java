package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.OffsetDateTime;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/** One visit with several services: server sums, snapshot, slots and idempotency. */
class MultiServiceApiTest extends BookingTestBase {

    private static String many(String slot, String... services) {
        return "{\"serviceIds\":[\"" + String.join("\",\"", services) + "\"],\"slotStart\":\"" + slot + "\"}";
    }

    @Test
    void sumsPriceAndTimeAndKeepsTheSnapshot() throws Exception {
        Salon salon = salon("Fade", 43.238, 76.889);
        specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 45, 5);
        String beard = service(salon, "Beard", 3000, 30, 10);

        JsonNode created = ok(booking("consumer-1", many(slot("10:00"), cut, beard)));
        assertThat(created.get("priceFromTenge").asInt()).isEqualTo(8000);
        assertThat(created.get("durationMinutes").asInt()).isEqualTo(75);
        assertThat(created.get("bufferMinutes").asInt()).isEqualTo(15);
        assertThat(created.get("serviceTitle").asString()).isEqualTo("Cut + Beard");
        assertThat(created.get("serviceId").asString()).isEqualTo(cut);
        assertThat(created.get("items")).hasSize(2);
        assertThat(created.get("items").get(1).get("serviceId").asString()).isEqualTo(beard);
        assertThat(created.get("addressText").asString()).isEqualTo("Abay 1");
        assertThat(created.get("latitude").asDouble()).isEqualTo(43.238);
        assertThat(created.get("paymentStatus").asString()).isEqualTo("not_selected");
        assertThat(created.get("reviewed").asBoolean()).isFalse();
        assertThat(OffsetDateTime.parse(created.get("slotEnd").asString()))
                .isEqualTo(OffsetDateTime.parse(created.get("slotStart").asString()).plusMinutes(90));

        jdbc.sql("UPDATE service_offer SET price_from_tenge = 9999").update();
        mvc.perform(get("/api/v1/consumer/appointments").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].priceFromTenge").value(8000))
                .andExpect(jsonPath("$[0].items[0].priceFromTenge").value(5000));
        // The whole 90 minutes are occupied.
        mvc.perform(booking("consumer-2", bookingJson(cut, null, slot("11:15"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
        ok(booking("consumer-2", bookingJson(cut, null, slot("11:30"))));
    }

    @Test
    void slotsUseTheSummedDuration() throws Exception {
        Salon salon = salon("Fade");
        specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        String beard = service(salon, "Beard", 3000, 60, 0);
        String path = "/api/v1/catalog/services/" + cut + "/slots?date=" + futureDate();

        assertThat(ok(get(path).with(as("c", "consumer")))).hasSize(41);
        assertThat(ok(get(path + "&serviceIds=" + cut + "," + beard).with(as("c", "consumer")))).hasSize(37);
        mvc.perform(get(path + "&serviceIds=" + beard).with(as("c", "consumer")))
                .andExpect(status().isBadRequest());
    }

    @Test
    void rejectsForeignDuplicateAndAmbiguousSelections() throws Exception {
        Salon salon = salon("Fade");
        Salon other = salon("Other");
        specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        String foreign = service(other, "Nails", 3000, 60, 0);

        mvc.perform(booking("consumer-1", many(slot("10:00"), cut, foreign)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("services_from_different_salons"));
        mvc.perform(booking("consumer-1", many(slot("10:00"), cut, cut))).andExpect(status().isBadRequest());
        mvc.perform(booking("consumer-1", "{\"slotStart\":\"" + slot("10:00") + "\"}")).andExpect(status().isBadRequest());
        mvc.perform(booking("consumer-1", "{\"serviceId\":\"" + cut + "\",\"serviceIds\":[\"" + cut + "\"],\"slotStart\":\""
                        + slot("10:00") + "\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test
    void sameKeyWithAnotherSelectionIsRejected() throws Exception {
        Salon salon = salon("Fade");
        specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 30, 0);
        String beard = service(salon, "Beard", 3000, 30, 0);
        var first = post("/api/v1/consumer/appointments").with(as("consumer-1", "consumer"))
                .header("Idempotency-Key", "multi-key-1").contentType("application/json").content(many(slot("10:00"), cut, beard));
        String id = ok(first).get("id").asString();
        assertThat(ok(first).get("id").asString()).isEqualTo(id);
        mvc.perform(post("/api/v1/consumer/appointments").with(as("consumer-1", "consumer"))
                        .header("Idempotency-Key", "multi-key-1").contentType("application/json")
                        .content(bookingJson(cut, null, slot("10:00"))))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("idempotency_key_reused"));
    }
}
