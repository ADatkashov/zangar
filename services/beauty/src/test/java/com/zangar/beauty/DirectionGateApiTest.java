package com.zangar.beauty;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** The whole Beauty direction (beauty.enabled) can be switched off without trapping existing bookings. */
class DirectionGateApiTest extends BookingTestBase {
    @AfterEach
    void reset() {
        TestFeatureFlags.DISABLED.clear();
    }

    private void off() {
        TestFeatureFlags.DISABLED.add("beauty.enabled");
    }

    private void refused(MockHttpServletRequestBuilder request) throws Exception {
        mvc.perform(request).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("feature_disabled"));
    }

    @Test
    void nothingNewIsOfferedButExistingBookingsStayManageable() throws Exception {
        Salon salon = salon("Switch");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        String mine = book("client-1", service, master, slot("10:00"));
        String theirs = book("client-2", service, master, slot("12:00"));
        jdbc.sql("UPDATE specialist SET subject = 'pro-off' WHERE id = CAST(:id AS uuid)").param("id", master).update();
        String slots = "?date=" + futureDate();
        ok(get("/api/v1/public/status")).get("enabled").asBoolean();
        off();

        mvc.perform(get("/api/v1/public/status")).andExpect(jsonPath("$.enabled").value(false));
        for (String path : List.of("/api/v1/public/categories", "/api/v1/public/salons", "/api/v1/public/salons/" + salon.id(),
                "/api/v1/public/salons/" + salon.id() + "/slots" + slots + "&serviceIds=" + service)) {
            refused(get(path));
        }
        refused(get("/api/v1/catalog/services").with(as("client-1", "consumer")));
        refused(booking("client-3", bookingJson(service, master, slot("14:00"))));
        refused(post("/api/v1/consumer/appointments/" + mine + "/reschedule").with(as("client-1", "consumer"))
                .contentType("application/json").content("{\"slotStart\":\"" + slot("15:00") + "\"}"));
        refused(post("/api/v1/pro/invite/accept").with(as("someone", "pro"))
                .contentType("application/json").content("{\"code\":\"x\"}"));
        refused(put("/api/v1/pro/availability").with(as("pro-off", "pro"))
                .contentType("application/json").content("{\"available\":true}"));
        refused(post("/api/v1/partner/specialists").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"name\":\"No\"}"));

        ok(get("/api/v1/consumer/appointments/" + mine).with(as("client-1", "consumer")));
        ok(get("/api/v1/consumer/appointments").with(as("client-1", "consumer")));
        ok(post("/api/v1/consumer/appointments/" + mine + "/cancel").with(as("client-1", "consumer")));
        ok(get("/api/v1/pro/appointments").with(as("pro-off", "pro")));
        ok(get("/api/v1/partner/appointments").with(as(salon.biz(), "business")));
        ok(get("/api/v1/partner/me").with(as(salon.biz(), "business")));
        ok(post("/api/v1/partner/appointments/" + theirs + "/confirm").with(as(salon.biz(), "business")));
        ok(post("/api/v1/partner/appointments/" + theirs + "/cancel").with(as(salon.biz(), "business")));
        ok(get("/api/v1/control/partners").with(control()));
        ok(get("/api/v1/control/appointments").with(control()));
        mvc.perform(delete("/api/v1/consumer/favorites/salons/" + salon.id()).with(as("client-1", "consumer")))
                .andExpect(status().isNoContent());
    }
}
