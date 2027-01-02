package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** Optional optimistic version of status changes, and precise constraint errors. */
class VersionAndConflictApiTest extends BookingTestBase {
    private MockHttpServletRequestBuilder partner(Salon salon, String id, String action) {
        return post("/api/v1/partner/appointments/" + id + "/" + action).with(as(salon.biz(), "business"));
    }

    private void stale(MockHttpServletRequestBuilder request) throws Exception {
        mvc.perform(request).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("stale_version"));
    }

    @Test
    void staleVersionIsRefusedAndAbsentVersionKeepsOldBehaviour() throws Exception {
        Salon salon = salon("Ver");
        String aida = specialist(salon, "Aida");
        String id = book("c-1", service(salon, "Cut", 5000, 60, 0), aida, slot("12:00"));

        stale(partner(salon, id, "confirm?expectedVersion=7"));
        mvc.perform(partner(salon, id, "confirm?expectedVersion=0")).andExpect(status().isOk())
                .andExpect(jsonPath("$.version").value(1));
        stale(partner(salon, id, "cancel?expectedVersion=0"));
        stale(partner(salon, id, "no-show?expectedVersion=0"));
        stale(post("/api/v1/consumer/appointments/" + id + "/cancel?expectedVersion=0").with(as("c-1", "consumer")));
        stale(post("/api/v1/consumer/appointments/" + id + "/reschedule?expectedVersion=0").with(as("c-1", "consumer"))
                .contentType("application/json").content("{\"slotStart\":\"" + slot("15:00") + "\"}"));
        mvc.perform(partner(salon, id, "cancel?expectedVersion=abc")).andExpect(status().isBadRequest());
        mvc.perform(partner(salon, id, "start")).andExpect(status().isOk());
    }

    @Test
    void racingChangesFromOneVersionApplyOnce() throws Exception {
        for (int round = 0; round < 6; round++) {
            Salon salon = salon("Race " + round);
            specialist(salon, "Aida");
            String id = book("r-" + round, service(salon, "Cut", 5000, 60, 0), null, slot("12:00"));
            var statuses = List.of(run(partner(salon, id, "confirm?expectedVersion=0")),
                            run(partner(salon, id, "decline?expectedVersion=0"))).stream()
                    .map(CompletableFuture::join).toList();
            assertThat(statuses).containsExactlyInAnyOrder(200, 409);
        }
    }

    @Test
    void consumerOverlapIsNotReportedAsASalonSlot() throws Exception {
        Salon first = salon("One");
        Salon second = salon("Two");
        specialist(first, "Aida");
        specialist(second, "Dana");
        book("c-1", service(first, "Cut", 5000, 60, 0), null, slot("12:00"));
        String service = service(second, "Nails", 4000, 60, 0);

        mvc.perform(booking("c-1", bookingJson(service, null, slot("12:00")))).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("consumer_time_conflict"));
    }

    private CompletableFuture<Integer> run(MockHttpServletRequestBuilder request) {
        return CompletableFuture.supplyAsync(() -> {
            try {
                return mvc.perform(request).andReturn().getResponse().getStatus();
            } catch (Exception e) {
                throw new IllegalStateException(e);
            }
        });
    }
}
