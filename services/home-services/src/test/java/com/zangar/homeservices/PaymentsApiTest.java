package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Payments (stage 9, mock provider): pay only after completion confirmation, idempotent intents,
 *  declined/pending/timeout/cancel, seeded mock methods, and Control refunds (partial and full). */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock"})
class PaymentsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception {
        return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString());
    }

    private JobFlow.Job completedConfirmed(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        // The JobFlow offer is "from"-priced, so the payable amount comes from an approved estimate (15000).
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/start")
                .with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates")
                .with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}"))
                .andExpect(status().isCreated());
        JsonNode est = body(mvc.perform(get("/api/v1/me/orders/" + j.id() + "/documents/estimate")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        String estimateId = est.get("lines").get(0).get("id").asString();
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + estimateId + "/approve")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/complete")
                .with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        return j;
    }

    private JsonNode createIntent(JobFlow.Job j, String key) throws Exception {
        return body(mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                .with(BookingApiTest.as(j.client(), "consumer")).header("Idempotency-Key", key))
                .andExpect(status().isCreated()).andReturn());
    }

    private JsonNode confirm(JobFlow.Job j, String intentId, String content) throws Exception {
        return body(mvc.perform(post("/api/v1/me/payments/" + intentId + "/confirm")
                .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(content))
                .andExpect(status().isOk()).andReturn());
    }

    @Test void payAfterCompletionConfirmationIsIdempotentAndRefundable() throws Exception {
        // Before completion is confirmed there is nothing to pay for.
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job early = flow.jobAtArrived(31);
        flow.finish(early);
        mvc.perform(post("/api/v1/me/orders/" + early.id() + "/payment-intents")
                .with(BookingApiTest.as(early.client(), "consumer")).header("Idempotency-Key", "early-1"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));

        JobFlow.Job j = completedConfirmed(32);
        JsonNode intent = createIntent(j, "pay-1");
        assertThat(intent.get("status").asString()).isEqualTo("created");
        assertThat(intent.get("provider").asString()).isEqualTo("mock");
        assertThat(intent.get("currency").asString()).isEqualTo("KZT");
        JsonNode detail = body(mvc.perform(get("/api/v1/me/orders/" + j.id())
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        assertThat(intent.get("amountTenge").asInt()).isEqualTo(detail.get("card").get("finalPrice").asInt());
        assertThat(intent.get("amountTenge").asInt()).isGreaterThan(0);

        // Same key and same active intent (different key) both replay the same intent.
        String intentId = intent.get("id").asString();
        mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                .with(BookingApiTest.as(j.client(), "consumer")).header("Idempotency-Key", "pay-1"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(intentId));
        mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                .with(BookingApiTest.as(j.client(), "consumer")).header("Idempotency-Key", "pay-2"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(intentId));
        mvc.perform(get("/api/v1/me/orders/" + j.id() + "/payment")
                .with(BookingApiTest.as("c-" + BookingApiTest.uid(), "consumer"))).andExpect(status().isNotFound());

        JsonNode paid = confirm(j, intentId, "{}");
        assertThat(paid.get("status").asString()).isEqualTo("succeeded");
        mvc.perform(post("/api/v1/me/payments/" + intentId + "/confirm")
                .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isConflict());
        mvc.perform(get("/api/v1/me/payments").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isForbidden());
        JsonNode mine = body(mvc.perform(get("/api/v1/me/payments")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        assertThat(mine.size()).isEqualTo(1);
        assertThat(mine.get(0).get("id").asString()).isEqualTo(intentId);

        int amount = paid.get("amountTenge").asInt();
        mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                .with(BookingApiTest.as(j.business(), "business")).contentType("application/json").content("{}"))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/me/orders/" + j.id() + "/payment")
                .with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("succeeded"))
                .andExpect(jsonPath("$.refundedTenge").value(0));
        mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                .with(BookingApiTest.control()).contentType("application/json").content("{\"amountTenge\":1000}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("partially_refunded"))
                .andExpect(jsonPath("$.refundedTenge").value(1000));
        mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                .with(BookingApiTest.control()).contentType("application/json")
                .content("{\"amountTenge\":" + (amount - 1000 + 1) + "}"))
                .andExpect(status().isConflict());
        mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                .with(BookingApiTest.control()).contentType("application/json").content("{}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("refunded"))
                .andExpect(jsonPath("$.refundedTenge").value(amount));
        // the two refunds that moved money are audited, the refused one is not (QA-0012)
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'finance.refund' AND resource_id = :r")
                .param("r", intentId).query(Long.class).single()).isEqualTo(2);
    }

    @Test void declinedThenRetryWithANewIntentSucceeds() throws Exception {
        JobFlow.Job j = completedConfirmed(33);
        JsonNode first = createIntent(j, "retry-1");
        JsonNode declined = confirm(j, first.get("id").asString(), "{\"scenario\":\"declined\"}");
        assertThat(declined.get("status").asString()).isEqualTo("failed");
        mvc.perform(post("/api/v1/me/payments/" + first.get("id").asString() + "/confirm")
                .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isConflict());

        JsonNode second = createIntent(j, "retry-2");
        assertThat(second.get("id").asString()).isNotEqualTo(first.get("id").asString());
        assertThat(confirm(j, second.get("id").asString(), "{}").get("status").asString()).isEqualTo("succeeded");
    }

    @Test void pendingSettlesOnNextConfirmAndTimeoutCanBeCancelled() throws Exception {
        JobFlow.Job a = completedConfirmed(34);
        JsonNode pendingIntent = createIntent(a, "pending-1");
        assertThat(confirm(a, pendingIntent.get("id").asString(), "{\"scenario\":\"pending\"}").get("status").asString())
                .isEqualTo("processing");
        assertThat(confirm(a, pendingIntent.get("id").asString(), "{}").get("status").asString()).isEqualTo("succeeded");

        JobFlow.Job b = completedConfirmed(35);
        JsonNode timedOut = createIntent(b, "timeout-1");
        assertThat(confirm(b, timedOut.get("id").asString(), "{\"scenario\":\"timeout\"}").get("status").asString())
                .isEqualTo("processing");
        mvc.perform(post("/api/v1/me/payments/" + timedOut.get("id").asString() + "/cancel")
                .with(BookingApiTest.as(b.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("cancelled"));
        mvc.perform(post("/api/v1/me/payments/" + timedOut.get("id").asString() + "/confirm")
                .with(BookingApiTest.as(b.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isConflict());
    }

    @Test void mockMethodsAreSeededCreatedAndDeleted() throws Exception {
        String consumer = "c-" + BookingApiTest.uid();
        JsonNode methods = body(mvc.perform(get("/api/v1/me/payment-methods")
                .with(BookingApiTest.as(consumer, "consumer"))).andExpect(status().isOk()).andReturn());
        assertThat(methods.size()).isEqualTo(3);
        assertThat(methods.get(0).get("isDefault").asBoolean()).isTrue();
        assertThat(methods.get(0).get("last4").asString()).isEqualTo("4587");

        JsonNode created = body(mvc.perform(post("/api/v1/me/payment-methods")
                .with(BookingApiTest.as(consumer, "consumer")).contentType("application/json")
                .content("{\"brand\":\"Test Card\",\"last4\":\"4242\"}"))
                .andExpect(status().isCreated()).andReturn());
        assertThat(created.get("isDefault").asBoolean()).isFalse();
        mvc.perform(delete("/api/v1/me/payment-methods/" + created.get("id").asString())
                .with(BookingApiTest.as(consumer, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(delete("/api/v1/me/payment-methods/" + created.get("id").asString())
                .with(BookingApiTest.as(consumer, "consumer"))).andExpect(status().isNotFound());
    }

    @Test void rolesAndOwnership() throws Exception {
        JobFlow.Job j = completedConfirmed(36);
        mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                .with(BookingApiTest.as(j.business(), "business")).header("Idempotency-Key", "role-1"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                .with(BookingApiTest.as("c-" + BookingApiTest.uid(), "consumer")).header("Idempotency-Key", "role-2"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("booking_not_found"));
        mvc.perform(post("/api/v1/control/payments/" + UUID.randomUUID() + "/refund")
                .with(BookingApiTest.control()).contentType("application/json").content("{}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("payment_not_found"));
        mvc.perform(get("/api/v1/me/payments")).andExpect(status().isUnauthorized());
    }
}
