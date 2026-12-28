package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.Callable;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/** Capacity of a salon: chosen masters, "any master" bookings, concurrency and reschedule. */
class CapacityApiTest extends BookingTestBase {

    private boolean available(String serviceId, String specialistId, String time) throws Exception {
        String specialist = specialistId == null ? "" : "&specialistId=" + specialistId;
        JsonNode slots = ok(get("/api/v1/catalog/services/" + serviceId + "/slots?date=" + futureDate() + specialist)
                .with(as("viewer", "consumer")));
        for (JsonNode slot : slots) {
            if (java.time.OffsetDateTime.parse(slot.get("start").asString()).isEqual(java.time.OffsetDateTime.parse(slot(time)))) {
                return slot.get("available").asBoolean();
            }
        }
        throw new AssertionError("No slot " + time);
    }

    @Test
    void anotherMastersBookingDoesNotBlockTheChosenMaster() throws Exception {
        Salon salon = salon("Fade");
        String ada = specialist(salon, "Ada");
        String ben = specialist(salon, "Ben");
        String cut = service(salon, "Cut", 5000, 60, 0);
        book("consumer-1", cut, ada, slot("10:00"));

        assertThat(available(cut, ben, "10:00")).isTrue();
        assertThat(available(cut, ada, "10:00")).isFalse();
        assertThat(available(cut, null, "10:00")).isTrue();
        book("consumer-2", cut, ben, slot("10:00"));
        assertThat(available(cut, null, "10:00")).isFalse();
    }

    @Test
    void anyMasterBookingKeepsOneMasterReserved() throws Exception {
        Salon salon = salon("Fade");
        String ada = specialist(salon, "Ada");
        String ben = specialist(salon, "Ben");
        String cut = service(salon, "Cut", 5000, 60, 0);
        book("consumer-1", cut, null, slot("10:00"));
        book("consumer-2", cut, ada, slot("10:00"));
        mvc.perform(booking("consumer-3", bookingJson(cut, ben, slot("10:00"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
    }

    @Test
    void anyMasterBookingIsNotStrandedByFragmentedSchedules() throws Exception {
        Salon salon = salon("Fade");
        String ada = specialist(salon, "Ada");
        String ben = specialist(salon, "Ben");
        String cut = service(salon, "Cut", 5000, 60, 0);
        book("consumer-1", cut, null, slot("10:00"));
        book("consumer-2", cut, ben, slot("10:45"));
        // Ada at 09:15 would leave nobody free for the whole 10:00-11:00 "any master" visit.
        mvc.perform(booking("consumer-3", bookingJson(cut, ada, slot("09:15"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
    }

    @Test
    void concurrentAnyMasterBookingsNeverOverbook() throws Exception {
        Salon salon = salon("Fade");
        specialist(salon, "Ada");
        specialist(salon, "Ben");
        String cut = service(salon, "Cut", 5000, 60, 0);
        for (String time : List.of("09:00", "11:00", "13:00", "15:00", "17:00")) {
            assertThat(race(8, i -> booking("racer-" + time + "-" + i, bookingJson(cut, null, slot(time)))))
                    .filteredOn(status -> status == 201).hasSize(2);
        }
    }

    @Test
    void concurrentReschedulesNeverOverbook() throws Exception {
        Salon salon = salon("Fade");
        specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        List<String> ids = new ArrayList<>();
        for (int i = 0; i < 6; i++) ids.add(book("mover-" + i, cut, null, slot("%02d:00".formatted(9 + i))));
        assertThat(race(6, i -> post("/api/v1/consumer/appointments/" + ids.get(i) + "/reschedule").with(as("mover-" + i, "consumer"))
                .contentType("application/json").content("{\"slotStart\":\"" + slot("18:00") + "\"}")))
                .filteredOn(status -> status == 200).hasSize(1);
    }

    @Test
    void rescheduleIntoOwnOtherVisitIsAConflictNotAServerError() throws Exception {
        Salon salon = salon("Fade");
        specialist(salon, "Ada");
        specialist(salon, "Ben");
        String cut = service(salon, "Cut", 5000, 60, 0);
        book("consumer-1", cut, null, slot("10:00"));
        String second = book("consumer-1", cut, null, slot("12:00"));
        mvc.perform(post("/api/v1/consumer/appointments/" + second + "/reschedule").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content("{\"slotStart\":\"" + slot("10:00") + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("consumer_time_conflict"));
    }

    @Test
    void replayStaysValidAfterTheSalonAssignsAMaster() throws Exception {
        Salon salon = salon("Fade");
        String ada = specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        var request = post("/api/v1/consumer/appointments").with(as("consumer-1", "consumer"))
                .header("Idempotency-Key", "replay-key-1").contentType("application/json")
                .content(bookingJson(cut, null, slot("10:00")));
        String id = ok(request).get("id").asString();
        ok(post("/api/v1/partner/appointments/" + id + "/confirm").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"specialistId\":\"" + ada + "\"}"));
        mvc.perform(request).andExpect(status().isCreated()).andExpect(jsonPath("$.id").value(id));
    }

    private interface Request {
        org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder build(int index);
    }

    private List<Integer> race(int threads, Request request) throws Exception {
        var pool = Executors.newFixedThreadPool(threads);
        var barrier = new CyclicBarrier(threads);
        try {
            List<Callable<Integer>> calls = new ArrayList<>();
            for (int i = 0; i < threads; i++) {
                int index = i;
                calls.add(() -> {
                    barrier.await();
                    return mvc.perform(request.build(index)).andReturn().getResponse().getStatus();
                });
            }
            List<Integer> statuses = new ArrayList<>();
            for (var future : pool.invokeAll(calls)) statuses.add(future.get());
            return statuses;
        } finally {
            pool.shutdown();
        }
    }
}
