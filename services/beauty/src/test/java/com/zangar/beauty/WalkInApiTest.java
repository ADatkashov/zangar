package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

/** The salon enters visits for people without an account; they occupy time and money like any other. */
class WalkInApiTest extends BookingTestBase {

    private MockHttpServletRequestBuilder walkIn(Salon salon, String key, String service, String master, String time,
                                                 String phone) {
        return post("/api/v1/partner/appointments").with(as(salon.biz(), "business"))
                .header("Idempotency-Key", key)
                .contentType("application/json")
                .content("{\"serviceIds\":[\"" + service + "\"],\"slotStart\":\"" + slot(time) + "\""
                        + (master == null ? "" : ",\"specialistId\":\"" + master + "\"")
                        + ",\"clientName\":\"Dana\",\"clientPhone\":\"" + phone + "\"}");
    }

    @Test
    void aSalonVisitIsConfirmedOccupiesTheTimeAndIsNotCountedAsAClient() throws Exception {
        Salon salon = salon("WalkIn");
        String master = specialist(salon, "Ada");
        String service = service(salon, "Cut", 5000, 60, 0);
        jdbc.sql("UPDATE specialist SET subject = 'pro-walk' WHERE id = CAST(:id AS uuid)").param("id", master).update();
        String key = UUID.randomUUID().toString();

        JsonNode created = body(mvc.perform(walkIn(salon, key, service, master, "10:00", "+7 701 123 45 67"))
                .andExpect(status().isCreated()).andReturn());
        String id = created.get("id").asString();
        assertThat(created.get("status").asString()).isEqualTo("assigned");
        assertThat(created.get("source").asString()).isEqualTo("salon");
        assertThat(created.get("clientName").asString()).isEqualTo("Dana");
        assertThat(created.get("clientPhoneMasked").asString()).isEqualTo("+7 *** *** 45 67");
        assertThat(created.get("clientContactSource").asString()).isEqualTo("salon");
        mvc.perform(walkIn(salon, key, service, master, "10:00", "+77011234567"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.id").value(id));
        mvc.perform(walkIn(salon, key, service, master, "12:00", "")).andExpect(status().isUnprocessableContent());
        mvc.perform(booking("client-1", bookingJson(service, master, slot("10:00")))).andExpect(status().isConflict());
        mvc.perform(walkIn(salon, UUID.randomUUID().toString(), service, master, "10:00", ""))
                .andExpect(status().isConflict());
        mvc.perform(walkIn(salon, UUID.randomUUID().toString(), service, null, "14:00", "12"))
                .andExpect(status().isBadRequest());
        assertThat(ok(get("/api/v1/pro/notifications").with(as("pro-walk", "pro"))).get("items")).isNotEmpty();

        jdbc.sql("UPDATE appointment_request SET slot_start = now() - interval '2 hours', "
                + "slot_end = now() - interval '1 hour' WHERE id = CAST(:id AS uuid)").param("id", id).update();
        ok(post("/api/v1/partner/appointments/" + id + "/start").with(as(salon.biz(), "business")));
        ok(post("/api/v1/partner/appointments/" + id + "/complete").with(as(salon.biz(), "business")));
        ok(post("/api/v1/partner/appointments/" + id + "/payment/confirm").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"amountTenge\":5000,\"method\":\"cash\"}"));
        JsonNode report = ok(get("/api/v1/partner/reports/finance?to=" + futureDate()).with(as(salon.biz(), "business")));
        assertThat(report.get("completedVisits").asInt()).isEqualTo(1);
        assertThat(report.get("uniqueClients").asInt()).isZero();
    }

    @Test
    void anotherSalonsServiceCannotBeUsed() throws Exception {
        Salon mine = salon("Mine");
        Salon other = salon("Other");
        String theirs = service(other, "Cut", 5000, 60, 0);
        specialist(other, "Ada");
        mvc.perform(walkIn(mine, UUID.randomUUID().toString(), theirs, null, "10:00", ""))
                .andExpect(status().isNotFound());
    }
}
