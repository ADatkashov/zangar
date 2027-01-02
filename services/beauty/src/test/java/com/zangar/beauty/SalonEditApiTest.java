package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** The salon edits its profile and specialists. */
class SalonEditApiTest extends BookingTestBase {
    private MockHttpServletRequestBuilder profile(String biz, String json) {
        return put("/api/v1/partner/me").with(as(biz, "business")).contentType("application/json").content(json);
    }

    private MockHttpServletRequestBuilder edit(Salon salon, String specialist, String name, boolean active) {
        return put("/api/v1/partner/specialists/" + specialist).with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"name\":\"" + name + "\",\"active\":" + active + "}");
    }

    @Test
    void salonEditsOnlyItsOwnProfile() throws Exception {
        Salon mine = salon("Mine");
        Salon other = salon("Other");
        var updated = ok(profile(mine.biz(), "{\"name\":\"New\",\"addressText\":\"Dostyk 5\",\"latitude\":43.2,\"longitude\":76.9}"));
        assertThat(updated.get("id").asString()).isEqualTo(mine.id());
        assertThat(updated.get("name").asString()).isEqualTo("New");
        assertThat(updated.get("city").asString()).isEqualTo("almaty");
        mvc.perform(get("/api/v1/partner/me").with(as(other.biz(), "business"))).andExpect(jsonPath("$.name").value("Other"));
        mvc.perform(profile(mine.biz(), "{\"name\":\"New\",\"latitude\":43.2}")).andExpect(status().isBadRequest());
        mvc.perform(profile(mine.biz(), "{\"name\":\" \"}")).andExpect(status().isBadRequest());
        mvc.perform(profile("nobody", "{\"name\":\"X\"}")).andExpect(status().isForbidden());
    }

    @Test
    void specialistIsRenamedDeactivatedAndReactivated() throws Exception {
        Salon salon = salon("Team");
        Salon other = salon("Other");
        String aida = specialist(salon, "Aida");
        String code = ok(post("/api/v1/partner/specialists/" + aida + "/invite").with(as(salon.biz(), "business")))
                .get("code").asString();

        mvc.perform(edit(other, aida, "Stolen", false)).andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("specialist_not_found"));
        mvc.perform(edit(salon, aida, "Aida K", false)).andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Aida K")).andExpect(jsonPath("$.active").value(false));
        mvc.perform(post("/api/v1/pro/invite/accept").with(as("pro-1", "pro"))
                .contentType("application/json").content("{\"code\":\"" + code + "\"}")).andExpect(status().isNotFound());
        mvc.perform(edit(salon, aida, "Aida K", true)).andExpect(jsonPath("$.active").value(true));
        assertThat(jdbc.sql("SELECT action FROM specialist_account_event ORDER BY id").query(String.class).list())
                .containsExactly("invited", "deactivated", "activated");
    }

    @Test
    void deactivatedSpecialistLosesProAndMayJoinAnotherSalon() throws Exception {
        Salon first = salon("First");
        Salon second = salon("Second");
        String a = specialist(first, "Aida");
        String b = specialist(second, "Aida");
        link(first, a, "pro-1");
        mvc.perform(edit(first, a, "Aida", false)).andExpect(status().isOk());
        mvc.perform(get("/api/v1/pro/me").with(as("pro-1", "pro"))).andExpect(status().isForbidden());
        link(second, b, "pro-1");
        mvc.perform(get("/api/v1/pro/me").with(as("pro-1", "pro"))).andExpect(jsonPath("$.id").value(b));
    }

    @Test
    void deactivationKeepsBookingPromises() throws Exception {
        Salon salon = salon("Busy");
        String aida = specialist(salon, "Aida");
        String dana = specialist(salon, "Dana");
        String service = service(salon, "Cut", 5000, 60, 0);
        String own = book("c-1", service, aida, slot("10:00"));
        book("c-2", service, null, slot("14:00"));

        mvc.perform(edit(salon, aida, "Aida", false)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("has_active_bookings"));
        ok(post("/api/v1/partner/appointments/" + own + "/decline").with(as(salon.biz(), "business")));
        mvc.perform(edit(salon, aida, "Aida", false)).andExpect(status().isOk());
        mvc.perform(edit(salon, dana, "Dana", false)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("has_active_bookings"));
    }

    private void link(Salon salon, String specialist, String subject) throws Exception {
        String code = ok(post("/api/v1/partner/specialists/" + specialist + "/invite").with(as(salon.biz(), "business")))
                .get("code").asString();
        ok(post("/api/v1/pro/invite/accept").with(as(subject, "pro"))
                .contentType("application/json").content("{\"code\":\"" + code + "\"}"));
    }
}
