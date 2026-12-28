package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

/** Direct payment: a claim is never a payment, only the own salon confirms, history is kept. */
class PaymentApiTest extends BookingTestBase {

    private record Visit(Salon salon, String id) {
        String consumerPath() { return "/api/v1/consumer/appointments/" + id + "/payment"; }
        String partnerPath() { return "/api/v1/partner/appointments/" + id + "/payment"; }
    }

    private Visit visit() throws Exception {
        Salon salon = salon("Fade");
        String master = specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        return new Visit(salon, completed(salon, "consumer-1", cut, master, "10:00"));
    }

    private MockHttpServletRequestBuilder choose(Visit visit, String consumer, String method) {
        return put(visit.consumerPath()).with(as(consumer, "consumer")).contentType("application/json")
                .content("{\"method\":\"" + method + "\"}");
    }

    private MockHttpServletRequestBuilder claim(Visit visit, String consumer) {
        return post(visit.consumerPath() + "/claim").with(as(consumer, "consumer"));
    }

    private MockHttpServletRequestBuilder confirm(Visit visit, String subject, int amount) {
        return post(visit.partnerPath() + "/confirm").with(as(subject, "business")).contentType("application/json")
                .content("{\"amountTenge\":" + amount + "}");
    }

    private MockHttpServletRequestBuilder reject(Visit visit, String subject) {
        return post(visit.partnerPath() + "/reject").with(as(subject, "business")).contentType("application/json")
                .content("{\"reason\":\"Nothing received\"}");
    }

    @Test
    void claimRejectClaimConfirm() throws Exception {
        Visit visit = visit();
        String biz = visit.salon().biz();
        mvc.perform(claim(visit, "consumer-1")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("payment_method_required"));
        mvc.perform(choose(visit, "consumer-1", "card")).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("payment_method_unavailable"));
        ok(choose(visit, "consumer-1", "transfer"));
        ok(choose(visit, "consumer-1", "transfer"));
        mvc.perform(reject(visit, biz)).andExpect(status().isConflict());

        ok(claim(visit, "consumer-1"));
        JsonNode claimed = ok(claim(visit, "consumer-1"));
        assertThat(claimed.get("status").asString()).isEqualTo("processing");
        assertThat(claimed.get("confirmedAt").isNull()).isTrue();
        mvc.perform(choose(visit, "consumer-1", "cash")).andExpect(status().isConflict());

        ok(reject(visit, biz));
        mvc.perform(reject(visit, biz)).andExpect(jsonPath("$.status").value("disputed"))
                .andExpect(jsonPath("$.rejectionReason").value("Nothing received"));
        ok(claim(visit, "consumer-1"));
        mvc.perform(confirm(visit, biz, 1)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("amount_mismatch"));
        ok(confirm(visit, biz, 5000));
        JsonNode paid = ok(confirm(visit, biz, 5000));

        assertThat(paid.get("status").asString()).isEqualTo("succeeded");
        assertThat(paid.get("commissionTenge").asInt()).isZero();
        assertThat(paid.get("history").valueStream().map(e -> e.get("action").asString()).toList())
                .containsExactly("method_selected", "claimed", "rejected", "claimed", "confirmed");
        mvc.perform(reject(visit, biz)).andExpect(status().isConflict());
        mvc.perform(get("/api/v1/consumer/appointments/" + visit.id()).with(as("consumer-1", "consumer")))
                .andExpect(jsonPath("$.paymentStatus").value("succeeded")).andExpect(jsonPath("$.paymentMethod").value("transfer"));
        assertThatThrownBy(() -> jdbc.sql("UPDATE appointment_payment SET status = 'created'").update())
                .hasMessageContaining("final");
        assertThatThrownBy(() -> jdbc.sql("UPDATE appointment_payment_event SET action = 'claimed'").update())
                .hasMessageContaining("append-only");
    }

    @Test
    void cashMayBeConfirmedWithoutAClaimOnlyAfterTheVisit() throws Exception {
        Salon salon = salon("Fade");
        specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        Visit pending = new Visit(salon, book("consumer-1", cut, null, slot("10:00")));
        ok(choose(pending, "consumer-1", "cash"));
        mvc.perform(claim(pending, "consumer-1")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(confirm(pending, salon.biz(), 5000)).andExpect(status().isConflict());

        for (String action : java.util.List.of("confirm", "assign", "start", "complete")) {
            var request = post("/api/v1/partner/appointments/" + pending.id() + "/" + action).with(as(salon.biz(), "business"));
            if ("assign".equals(action)) {
                String master = jdbc.sql("SELECT id::text FROM specialist").query(String.class).single();
                request.contentType("application/json").content("{\"specialistId\":\"" + master + "\"}");
            }
            ok(request);
        }
        mvc.perform(confirm(pending, salon.biz(), 5000)).andExpect(jsonPath("$.status").value("succeeded"))
                .andExpect(jsonPath("$.method").value("cash"));
    }

    @Test
    void foreignConsumersAndSalonsCannotTouchAPayment() throws Exception {
        Visit visit = visit();
        Salon other = salon("Other");
        ok(choose(visit, "consumer-1", "partner_qr"));
        ok(claim(visit, "consumer-1"));

        mvc.perform(get(visit.consumerPath()).with(as("consumer-2", "consumer"))).andExpect(status().isNotFound());
        mvc.perform(choose(visit, "consumer-2", "cash")).andExpect(status().isNotFound());
        mvc.perform(claim(visit, "consumer-2")).andExpect(status().isNotFound());
        mvc.perform(get(visit.partnerPath()).with(as(other.biz(), "business"))).andExpect(status().isNotFound());
        mvc.perform(confirm(visit, other.biz(), 5000)).andExpect(status().isNotFound());
        mvc.perform(reject(visit, other.biz())).andExpect(status().isNotFound());
        mvc.perform(post(visit.partnerPath() + "/confirm").with(as("consumer-1", "consumer"))
                        .contentType("application/json").content("{\"amountTenge\":5000}"))
                .andExpect(status().isForbidden());
        mvc.perform(get(visit.consumerPath()).with(as("consumer-1", "consumer")))
                .andExpect(jsonPath("$.status").value("processing"));
    }

    @Test
    void nobodyConfirmsTheirOwnVisit() throws Exception {
        Salon salon = salon("Fade");
        String master = specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        Visit own = new Visit(salon, completed(salon, salon.biz(), cut, master, "10:00"));
        mvc.perform(confirm(own, salon.biz(), 5000)).andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("self_confirmation"));
    }
}
