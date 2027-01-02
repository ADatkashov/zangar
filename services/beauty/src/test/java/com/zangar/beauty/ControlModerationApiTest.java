package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/** Suspension keeps entities out of the public catalog and new bookings; existing bookings stay visible. */
class ControlModerationApiTest extends BookingTestBase {
    private void suspend(String kind, String id) throws Exception {
        mvc.perform(post("/api/v1/control/" + kind + "/" + id + "/suspend").with(control())
                .contentType("application/json").content("{\"reason\":\"complaints\"}")).andExpect(status().isNoContent());
    }

    private void restore(String kind, String id) throws Exception {
        mvc.perform(post("/api/v1/control/" + kind + "/" + id + "/restore").with(control())).andExpect(status().isNoContent());
    }

    private long audited(String targetId) {
        return jdbc.sql("SELECT count(*) FROM control_audit_log WHERE target_id = :id").param("id", targetId)
                .query(Long.class).single();
    }

    @Test
    void salonSuspensionAndRestore() throws Exception {
        Salon salon = salon("Moderated");
        String master = specialist(salon, "Aida");
        String service = service(salon, "Cut", 5000, 60, 0);
        String booking = book("client-1", service, master, slot("10:00"));

        suspend("partners", salon.id());
        suspend("partners", salon.id()); // idempotent, one audit row (plus partner.created)
        assertThat(audited(salon.id())).isEqualTo(2);
        assertThat(ok(get("/api/v1/public/salons")).get("total").asInt()).isZero();
        mvc.perform(get("/api/v1/public/salons/" + salon.id())).andExpect(status().isNotFound());
        assertThat(ok(get("/api/v1/catalog/services").with(as("client-1", "consumer"))).get("total").asInt()).isZero();
        mvc.perform(get("/api/v1/catalog/services/" + service + "/slots?date=" + futureDate()).with(as("c", "consumer")))
                .andExpect(status().isNotFound());
        mvc.perform(booking("client-2", bookingJson(service, master, slot("12:00"))))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));

        ok(get("/api/v1/consumer/appointments/" + booking).with(as("client-1", "consumer")));
        ok(get("/api/v1/partner/appointments/" + booking).with(as(salon.biz(), "business")));
        ok(post("/api/v1/partner/appointments/" + booking + "/confirm").with(as(salon.biz(), "business")));
        assertThat(ok(get("/api/v1/partner/me").with(as(salon.biz(), "business"))).get("suspended").asBoolean()).isTrue();
        assertThat(ok(get("/api/v1/control/partners?suspended=true").with(control())).get("total").asInt()).isEqualTo(1);
        JsonNode detail = ok(get("/api/v1/control/partners/" + salon.id()).with(control()));
        assertThat(detail.get("partner").get("suspensionReason").asString()).isEqualTo("complaints");
        assertThat(detail.get("memberCount").asInt()).isEqualTo(1);
        assertThat(detail.get("appointmentsByStatus").get("assigned").asInt()).isEqualTo(1);

        restore("partners", salon.id());
        assertThat(ok(get("/api/v1/public/salons")).get("total").asInt()).isEqualTo(1);
        book("client-2", service, master, slot("12:00"));
    }

    @Test
    void suspendedSpecialistTakesNoNewBookings() throws Exception {
        Salon salon = salon("Masters");
        String master = specialist(salon, "Aida");
        String service = service(salon, "Cut", 5000, 60, 0);
        String booking = book("client-1", service, master, slot("10:00"));

        suspend("specialists", master);
        assertThat(ok(get("/api/v1/public/salons/" + salon.id())).get("specialists")).isEmpty();
        mvc.perform(booking("client-2", bookingJson(service, master, slot("12:00"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_not_available"));
        // No bookable master remains, so "any master" finds no room either.
        mvc.perform(booking("client-2", bookingJson(service, null, slot("12:00"))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
        ok(get("/api/v1/partner/appointments/" + booking).with(as(salon.biz(), "business")));
        ok(get("/api/v1/consumer/appointments/" + booking).with(as("client-1", "consumer")));

        restore("specialists", master);
        book("client-2", service, master, slot("12:00"));
        assertThat(audited(master)).isEqualTo(2);
    }

    @Test
    void suspendedServiceLeavesTheCatalog() throws Exception {
        Salon salon = salon("Services");
        String master = specialist(salon, "Aida");
        String cut = service(salon, "Cut", 5000, 60, 0);
        String shave = service(salon, "Shave", 3000, 30, 0);
        String booking = book("client-1", cut, master, slot("10:00"));

        suspend("services", cut);
        JsonNode detail = ok(get("/api/v1/public/salons/" + salon.id()));
        assertThat(detail.get("services").findValuesAsString("id")).containsExactly(shave);
        assertThat(detail.get("salon").get("minPriceTenge").asInt()).isEqualTo(3000);
        mvc.perform(get("/api/v1/catalog/services/" + cut).with(as("c", "consumer"))).andExpect(status().isNotFound());
        mvc.perform(booking("client-2", bookingJson(cut, master, slot("12:00")))).andExpect(status().isNotFound());
        assertThat(ok(get("/api/v1/consumer/appointments/" + booking).with(as("client-1", "consumer")))
                .get("items").get(0).get("serviceId").asString()).isEqualTo(cut);
        restore("services", cut);
        ok(get("/api/v1/catalog/services/" + cut).with(as("c", "consumer")));
    }

    @Test
    void moderationNeedsAReasonAndAnExistingTarget() throws Exception {
        Salon salon = salon("Guarded");
        mvc.perform(post("/api/v1/control/partners/" + salon.id() + "/suspend").with(control())
                .contentType("application/json").content("{\"reason\":\" \"}")).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/control/partners/" + salon.id() + "/suspend").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"reason\":\"x\"}")).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/services/00000000-0000-4000-8000-00000000dead/restore").with(control()))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
    }

    @Test
    void dashboardCountsVisitsAndOnlyConfirmedDirectMoney() throws Exception {
        Salon salon = salon("Money");
        String master = specialist(salon, "Aida");
        String service = service(salon, "Cut", 5000, 60, 0);
        String paid = completed(salon, "client-1", service, master, "10:00");
        String claimed = completed(salon, "client-2", service, master, "12:00");
        for (String[] visit : new String[][] {{paid, "client-1"}, {claimed, "client-2"}}) {
            ok(put("/api/v1/consumer/appointments/" + visit[0] + "/payment").with(as(visit[1], "consumer"))
                    .contentType("application/json").content("{\"method\":\"cash\"}"));
            ok(post("/api/v1/consumer/appointments/" + visit[0] + "/payment/claim").with(as(visit[1], "consumer")));
        }
        ok(post("/api/v1/partner/appointments/" + paid + "/payment/confirm").with(as(salon.biz(), "business"))
                .contentType("application/json").content("{\"amountTenge\":5000}"));

        String period = "from=" + futureDate().minusDays(5) + "&to=" + futureDate();
        JsonNode summary = ok(get("/api/v1/control/summary?" + period).with(control()));
        assertThat(summary.get("appointmentsTotal").asInt()).isEqualTo(2);
        assertThat(summary.get("appointmentsByStatus").get("completed").asInt()).isEqualTo(2);
        assertThat(summary.get("appointmentsByStatus").get("pending").asInt()).isZero();
        assertThat(summary.get("confirmedPayments").asInt()).isEqualTo(1);
        assertThat(summary.get("confirmedRevenueTenge").asInt()).isEqualTo(5000);
        assertThat(ok(get("/api/v1/control/summary?city=astana").with(control())).get("appointmentsTotal").asInt()).isZero();
        mvc.perform(get("/api/v1/control/summary?from=2020-01-01&to=2026-01-01").with(control()))
                .andExpect(status().isBadRequest());

        JsonNode page = ok(get("/api/v1/control/appointments?city=almaty&size=1&" + period).with(control()));
        assertThat(page.get("total").asInt()).isEqualTo(2);
        assertThat(page.get("hasNext").asBoolean()).isTrue();
        JsonNode detail = ok(get("/api/v1/control/appointments/" + paid).with(control()));
        assertThat(detail.get("history").findValuesAsString("action")).containsExactly("create", "confirm", "start", "complete");
        assertThat(detail.toString()).doesNotContain("client-1");
        mvc.perform(get("/api/v1/control/appointments?size=101").with(control())).andExpect(status().isBadRequest());
    }
}
