package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import io.micrometer.core.instrument.MeterRegistry;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import tools.jackson.databind.JsonNode;

/** Salon and platform figures, the change feed and the booking counters. */
class ReportAndRealtimeApiTest extends BookingTestBase {
    @Autowired MeterRegistry meters;

    @Test
    void figuresMatchCompletedVisitsAndConfirmedPayments() throws Exception {
        Salon salon = salon("Money");
        Salon other = salon("Other");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String paid = completed(salon, "client-1", service, master, "10:00");
        completed(salon, "client-2", service, master, "12:00");
        book("client-3", service, master, slot("14:00"));
        ok(put("/api/v1/consumer/appointments/" + paid + "/payment").with(as("client-1", "consumer"))
                .contentType("application/json").content("{\"method\":\"cash\"}"));
        ok(post("/api/v1/partner/appointments/" + paid + "/payment/confirm").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"amountTenge\":5000}"));
        String range = "?from=" + futureDate().minusDays(10) + "&to=" + futureDate();

        JsonNode report = ok(get("/api/v1/partner/reports/finance" + range).with(as(salon.biz(), "business")));
        assertThat(report.get("appointmentsTotal").asInt()).isEqualTo(3);
        assertThat(report.get("completedVisits").asInt()).isEqualTo(2);
        assertThat(report.get("completedValueTenge").asInt()).isEqualTo(10000);
        assertThat(report.get("receivedTenge").asInt()).isEqualTo(5000);
        assertThat(report.get("unpaidVisits").asInt()).isEqualTo(1);
        assertThat(report.get("uniqueClients").asInt()).isEqualTo(2);
        assertThat(report.get("specialists").get(0).get("bookedMinutes").asInt()).isEqualTo(120);
        assertThat(report.get("services").get(0).get("completedCount").asInt()).isEqualTo(2);
        assertThat(report.toString()).doesNotContain("client-1");
        assertThat(ok(get("/api/v1/partner/reports/finance" + range).with(as(other.biz(), "business")))
                .get("appointmentsTotal").asInt()).isZero();

        JsonNode platform = ok(get("/api/v1/control/analytics" + range).with(control()));
        assertThat(platform.get("topSalons").get(0).get("name").asString()).isEqualTo("Money");
        assertThat(platform.get("topSalons").get(0).get("receivedTenge").asInt()).isEqualTo(5000);
        assertThat(platform.toString()).doesNotContain("client-1");
        mvc.perform(get("/api/v1/control/analytics").with(as("nobody", "control"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/partner/reports/finance?from=2020-01-01&to=2030-01-01").with(as(salon.biz(), "business")))
                .andExpect(status().isBadRequest());
    }

    @Test
    void theChangeFeedIsScopedAndReplaysFromTheCursor() throws Exception {
        Salon salon = salon("Live");
        Salon other = salon("Quiet");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String cursor = ok(get("/api/v1/partner/realtime/events").with(as(salon.biz(), "business"))).get("cursor").asString();
        double before = meters.counter("zangar.beauty.appointment.transitions", "action", "create", "actor", "consumer").count();
        String id = book("client-1", service, master, slot("10:00"));

        for (var request : List.of(get("/api/v1/partner/realtime/events?cursor=" + cursor).with(as(salon.biz(), "business")),
                get("/api/v1/consumer/realtime/events?cursor=" + cursor).with(as("client-1", "consumer")))) {
            JsonNode page = ok(request);
            assertThat(page.get("events").get(0).get("appointmentId").asString()).isEqualTo(id);
            assertThat(page.get("events").get(0).get("action").asString()).isEqualTo("create");
            // A recent event stays ahead of the cursor, so a slower transaction cannot be skipped.
            assertThat(page.get("cursor").asString()).isEqualTo(cursor);
        }
        assertThat(ok(get("/api/v1/partner/realtime/events?cursor=0").with(as(other.biz(), "business"))).get("events")).isEmpty();
        assertThat(ok(get("/api/v1/consumer/realtime/events?cursor=0").with(as("client-2", "consumer"))).get("events")).isEmpty();
        mvc.perform(get("/api/v1/consumer/realtime/events?cursor=abc").with(as("client-1", "consumer")))
                .andExpect(status().isBadRequest());
        assertThat(meters.counter("zangar.beauty.appointment.transitions", "action", "create", "actor", "consumer").count())
                .isEqualTo(before + 1);
    }
}
