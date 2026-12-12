package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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

/** Sandbox settlement: commission is snapshot from bps config, success records payable+commission
 *  legs, a refund claws back the partner leg (the commission leg follows the current contract). */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class PaymentsSettlementTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    private JsonNode body(MvcResult r) throws Exception {
        return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString());
    }

    private JobFlow.Job completedConfirmed(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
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

    @Test void commissionSnapshotSettlementAndRefundClawback() throws Exception {
        JobFlow.Job j = completedConfirmed(41);
        JsonNode intent = body(mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                        .with(BookingApiTest.as(j.client(), "consumer")).header("Idempotency-Key", "settle-1"))
                .andExpect(status().isCreated()).andReturn());
        // 1000 bps = 10% of the 15000 approved estimate, snapshot on the intent.
        assertThat(intent.get("amountTenge").asInt()).isEqualTo(15000);
        assertThat(intent.get("commissionTenge").asInt()).isEqualTo(1500);
        String intentId = intent.get("id").asString();

        // No settlement exists before the payment succeeds.
        JsonNode before = body(mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(before.get("entries").size()).isEqualTo(0);
        assertThat(before.get("partnerPayableTenge").asInt()).isEqualTo(0);

        mvc.perform(post("/api/v1/me/payments/" + intentId + "/confirm")
                        .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("succeeded"));

        JsonNode settled = body(mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(settled.get("partnerPayableTenge").asInt()).isEqualTo(15000);
        assertThat(settled.get("platformCommissionTenge").asInt()).isEqualTo(1500);
        assertThat(settled.get("entries").size()).isEqualTo(2);
        JsonNode payable = settled.get("entries").get(0);
        assertThat(payable.get("kind").asString()).isEqualTo("partner_payable");
        assertThat(payable.get("partnerId").isNull()).isFalse();
        JsonNode commission = settled.get("entries").get(1);
        assertThat(commission.get("kind").asString()).isEqualTo("platform_commission");
        assertThat(commission.get("partnerId").isNull()).isTrue();

        // The simulated ledger is Control-only: the paying consumer cannot read it.
        mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isForbidden());

        mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"amountTenge\":5000}"))
                .andExpect(status().isOk());
        JsonNode after = body(mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(after.get("entries").size()).isEqualTo(3);
        assertThat(after.get("partnerPayableTenge").asInt()).isEqualTo(10000);
        // Commission is not refunded under the current contract (see PAYMENTS.md).
        assertThat(after.get("platformCommissionTenge").asInt()).isEqualTo(1500);
    }
}
