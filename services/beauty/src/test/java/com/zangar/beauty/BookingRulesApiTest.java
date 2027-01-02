package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.beauty.appointment.application.PendingExpiry;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

/** Time rules of a booking with their shipped values, and the guards of a salon's working time. */
class BookingRulesApiTest extends BookingTestBase {
    @DynamicPropertySource
    static void rules(DynamicPropertyRegistry r) {
        r.add("zangar.booking.start-early-window", () -> "PT30M");
        r.add("zangar.booking.pending-ttl", () -> "PT24H");
        r.add("zangar.booking.max-live-per-consumer", () -> "2");
    }

    @Autowired PendingExpiry expiry;

    private MockHttpServletRequestBuilder partner(Salon salon, String path) {
        return post("/api/v1/partner/appointments/" + path).with(as(salon.biz(), "business"));
    }

    private void moveTo(String id, String offsetFromNow) {
        jdbc.sql("UPDATE appointment_request SET slot_start = now() + CAST(:offset AS interval), "
                        + "slot_end = now() + CAST(:offset AS interval) + interval '1 hour' WHERE id = CAST(:id AS uuid)")
                .param("offset", offsetFromNow).param("id", id).update();
    }

    private String statusOf(String id) {
        return jdbc.sql("SELECT status FROM appointment_request WHERE id = CAST(:id AS uuid)")
                .param("id", id).query(String.class).single();
    }

    @Test
    void aFutureVisitCannotBeStartedCompletedOrReviewed() throws Exception {
        Salon salon = salon("Early");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        jdbc.sql("UPDATE specialist SET subject = 'pro-early' WHERE id = CAST(:id AS uuid)").param("id", master).update();
        String id = book("client-1", service, master, slot("12:00"));
        ok(partner(salon, id + "/confirm"));

        mvc.perform(partner(salon, id + "/start")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("too_early"));
        ok(post("/api/v1/pro/appointments/" + id + "/accept").with(as("pro-early", "pro")));
        mvc.perform(post("/api/v1/pro/appointments/" + id + "/start").with(as("pro-early", "pro")))
                .andExpect(jsonPath("$.code").value("too_early"));
        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/review").with(as("client-1", "consumer"))
                .contentType("application/json").content("{\"rating\":5}")).andExpect(status().isConflict());

        moveTo(id, "10 minutes");
        ok(partner(salon, id + "/start"));
        ok(partner(salon, id + "/complete"));
    }

    @Test
    void aConfirmedVisitCannotBeCancelledOrMovedByTheClientAfterItStarted() throws Exception {
        Salon salon = salon("Window");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String id = book("client-1", service, master, slot("12:00"));
        String policy = "/api/v1/consumer/appointments/" + id + "/cancellation-policy";
        assertThat(ok(get(policy).with(as("client-1", "consumer"))).get("until").isNull()).isTrue();
        ok(partner(salon, id + "/confirm"));
        assertThat(ok(get(policy).with(as("client-1", "consumer"))).get("until").isNull()).isFalse();
        moveTo(id, "-1 minute");

        assertThat(ok(get(policy).with(as("client-1", "consumer"))).get("cancellable").asBoolean()).isFalse();
        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/cancel").with(as("client-1", "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("cancel_window_closed"));
        mvc.perform(post("/api/v1/consumer/appointments/" + id + "/reschedule").with(as("client-1", "consumer"))
                        .contentType("application/json").content("{\"slotStart\":\"" + slot("15:00") + "\"}"))
                .andExpect(jsonPath("$.code").value("cancel_window_closed"));
        ok(partner(salon, id + "/no-show"));
    }

    @Test
    void unansweredRequestsExpireAndReleaseTheTime() throws Exception {
        Salon salon = salon("Expiry");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String stale = book("client-1", service, master, slot("10:00"));
        String past = book("client-2", service, master, slot("12:00"));
        String fresh = book("client-3", service, master, slot("14:00"));
        String confirmed = book("client-4", service, master, slot("16:00"));
        ok(partner(salon, confirmed + "/confirm"));
        jdbc.sql("UPDATE appointment_request SET updated_at = now() - interval '25 hours' WHERE id = CAST(:id AS uuid)")
                .param("id", stale).update();
        moveTo(past, "-2 hours");
        moveTo(confirmed, "-4 hours");

        expiry.expire();

        assertThat(statusOf(stale)).isEqualTo("cancelled");
        assertThat(statusOf(past)).isEqualTo("cancelled");
        assertThat(statusOf(fresh)).isEqualTo("pending");
        assertThat(statusOf(confirmed)).isEqualTo("assigned");
        JsonNode feed = ok(get("/api/v1/me/notifications").with(as("client-1", "consumer")));
        assertThat(feed.get("items").get(0).get("action").asString()).isEqualTo("cancel");
        book("client-5", service, master, slot("10:00"));
    }

    @Test
    void oneAccountCannotHoldUnlimitedBookings() throws Exception {
        Salon salon = salon("Limit");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        book("client-1", service, master, slot("10:00"));
        book("client-1", service, master, slot("12:00"));
        mvc.perform(booking("client-1", bookingJson(service, master, slot("14:00"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("booking_limit_reached"));
    }

    @Test
    void rescheduleSlotsDoNotBlockTheVisitItself() throws Exception {
        Salon salon = salon("Move");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String id = book("client-1", service, master, slot("12:00"));
        String mine = "/api/v1/consumer/appointments/" + id + "/reschedule-slots?date=" + futureDate();

        assertThat(available(ok(get("/api/v1/catalog/services/" + service + "/slots?date=" + futureDate()
                + "&specialistId=" + master).with(as("client-1", "consumer"))), "12:00")).isFalse();
        assertThat(available(ok(get(mine).with(as("client-1", "consumer"))), "12:15")).isTrue();
        assertThat(available(ok(get("/api/v1/partner/appointments/" + id + "/reschedule-slots?date=" + futureDate())
                .with(as(salon.biz(), "business"))), "12:15")).isTrue();
        mvc.perform(get(mine).with(as("client-2", "consumer"))).andExpect(status().isNotFound());

        // A service the salon stopped offering does not strand the visits already booked for it.
        jdbc.sql("UPDATE service_offer SET active = false WHERE id = CAST(:id AS uuid)").param("id", service).update();
        ok(get(mine).with(as("client-1", "consumer")));
        ok(post("/api/v1/consumer/appointments/" + id + "/reschedule").with(as("client-1", "consumer"))
                .contentType("application/json").content("{\"slotStart\":\"" + slot("12:15") + "\"}"));
    }

    private boolean available(JsonNode slots, String time) {
        var wanted = java.time.OffsetDateTime.parse(slot(time)).toInstant();
        return slots.valueStream()
                .filter(s -> java.time.OffsetDateTime.parse(s.get("start").asString()).toInstant().equals(wanted))
                .findFirst().orElseThrow().get("available").asBoolean();
    }

    @Test
    void workingTimeCannotBeTakenFromUnderActiveBookings() throws Exception {
        Salon salon = salon("Guard");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        jdbc.sql("UPDATE specialist SET subject = 'pro-guard' WHERE id = CAST(:id AS uuid)").param("id", master).update();
        String id = book("client-1", service, master, slot("18:00"));
        String unavailable = "{\"available\":false}";

        mvc.perform(put("/api/v1/partner/specialists/" + master + "/availability").with(as(salon.biz(), "business"))
                        .contentType("application/json").content(unavailable))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("has_active_bookings"));
        mvc.perform(put("/api/v1/pro/availability").with(as("pro-guard", "pro"))
                        .contentType("application/json").content(unavailable))
                .andExpect(jsonPath("$.code").value("has_active_bookings"));
        mvc.perform(scheduleRequest(salon, "09:00:00", "17:00:00")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("schedule_conflicts_bookings"));
        mvc.perform(scheduleRequest(salon, "10:00:00", "19:00:00")).andExpect(status().isNoContent());

        ok(partner(salon, id + "/decline"));
        mvc.perform(scheduleRequest(salon, "09:00:00", "17:00:00")).andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/pro/availability").with(as("pro-guard", "pro"))
                .contentType("application/json").content(unavailable)).andExpect(status().isNoContent());
    }

    private MockHttpServletRequestBuilder scheduleRequest(Salon salon, String from, String to) {
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            days.append(weekday == 1 ? "" : ",")
                    .append("{\"weekday\":" + weekday + ",\"startTime\":\"" + from + "\",\"endTime\":\"" + to + "\"}");
        }
        return put("/api/v1/partner/schedule").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"days\":[" + days + "]}");
    }

    @Test
    void malformedRequestsAreTheCallersFault() throws Exception {
        Salon salon = salon("Bad");
        String service = service(salon, "Cut", 5000, 60, 0);
        mvc.perform(booking("client-1", "{broken")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));
        mvc.perform(get("/api/v1/catalog/services/" + service + "/slots").with(as("client-1", "consumer")))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/consumer/appointments").with(as("client-1", "consumer"))
                .contentType("text/plain").content("x")).andExpect(status().isUnsupportedMediaType());
    }

    @Test
    void readMarkersAreKeptPerApp() throws Exception {
        Salon salon = salon("Markers");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String id = book("client-1", service, master, slot("12:00"));
        String other = salon("Elsewhere").biz();
        assertThat(other).isNotBlank();
        // The owner of the salon is also a client of another visit.
        ok(partner(salon, id + "/confirm"));
        book(salon.biz(), service, master, slot("14:00"));
        ok(post("/api/v1/consumer/appointments/" + id + "/cancel").with(as("client-1", "consumer")));

        long before = ok(get("/api/v1/partner/notifications").with(as(salon.biz(), "business"))).get("unread").asLong();
        assertThat(before).isPositive();
        mvc.perform(post("/api/v1/me/notifications/read").with(as(salon.biz(), "consumer")))
                .andExpect(status().is2xxSuccessful());
        assertThat(ok(get("/api/v1/partner/notifications").with(as(salon.biz(), "business"))).get("unread").asLong())
                .isEqualTo(before);
    }
}
