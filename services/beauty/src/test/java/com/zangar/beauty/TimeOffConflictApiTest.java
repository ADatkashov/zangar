package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.concurrent.CompletableFuture;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** Time off never breaks a booking already promised. */
class TimeOffConflictApiTest extends BookingTestBase {
    private MockHttpServletRequestBuilder timeOff(Salon salon, String specialist, String from, String to) {
        return post("/api/v1/partner/specialists/" + specialist + "/time-off").with(as(salon.biz(), "business"))
                .contentType("application/json")
                .content("{\"startsAt\":\"" + slot(from) + "\",\"endsAt\":\"" + slot(to) + "\"}");
    }

    @Test
    void refusesOverlapWithOwnBookingAndAllowsTheRest() throws Exception {
        Salon salon = salon("Off");
        String aida = specialist(salon, "Aida");
        String service = service(salon, "Cut", 5000, 60, 0);
        String booking = book("c-1", service, aida, slot("12:00"));

        mvc.perform(timeOff(salon, aida, "12:30", "14:00")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("has_active_bookings"));
        mvc.perform(timeOff(salon, aida, "13:00", "14:00")).andExpect(status().isCreated());
        ok(post("/api/v1/partner/appointments/" + booking + "/decline").with(as(salon.biz(), "business")));
        mvc.perform(timeOff(salon, aida, "11:00", "13:00")).andExpect(status().isCreated());
    }

    @Test
    void refusesWhenABookingWithoutSpecialistWouldLoseItsLastMaster() throws Exception {
        Salon salon = salon("Any");
        String aida = specialist(salon, "Aida");
        String dana = specialist(salon, "Dana");
        String service = service(salon, "Cut", 5000, 60, 0);
        book("c-1", service, null, slot("12:00"));

        mvc.perform(timeOff(salon, aida, "12:00", "13:00")).andExpect(status().isCreated());
        mvc.perform(timeOff(salon, dana, "12:00", "13:00")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("has_active_bookings"));
    }

    @Test
    void anotherSalonsSpecialistIsNotFound() throws Exception {
        Salon mine = salon("Mine");
        Salon other = salon("Other");
        String theirs = specialist(other, "Aida");
        mvc.perform(timeOff(mine, theirs, "12:00", "13:00")).andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("specialist_not_found"));
    }

    @Test
    void bookingAndTimeOffCannotBothWin() throws Exception {
        for (int round = 0; round < 6; round++) {
            Salon salon = salon("Race " + round);
            String aida = specialist(salon, "Aida");
            String service = service(salon, "Cut", 5000, 60, 0);
            var booking = booking("racer-" + round, bookingJson(service, aida, slot("12:00")));
            var off = timeOff(salon, aida, "12:00", "13:00");
            var statuses = List.of(run(booking), run(off)).stream().map(CompletableFuture::join).toList();

            assertThat(statuses).filteredOn(code -> code == 201).hasSize(1);
            assertThat(statuses).filteredOn(code -> code == 409).hasSize(1);
        }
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
