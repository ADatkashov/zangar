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
        assertThat(intent.get("commissionTenge").asInt()).isEqualTo(0);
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
        assertThat(settled.get("partnerPayableTenge").asInt()).isEqualTo(13500);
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

        String refundKey = java.util.UUID.randomUUID().toString();
        for (int attempt = 0; attempt < 2; attempt++) {
            mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                            .header("Idempotency-Key", refundKey)
                            .with(BookingApiTest.control()).contentType("application/json")
                            .content("{\"amountTenge\":5000}"))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.refundedTenge").value(5000));
        }
        JsonNode after = body(mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(after.get("entries").size()).isEqualTo(4);
        assertThat(after.get("partnerPayableTenge").asInt()).isEqualTo(9000);
        String path = "/api/v1/control/payments/payouts";
        String partnerId = payable.get("partnerId").asString();
        mvc.perform(get(path).param("partnerId", partnerId)).andExpect(status().isUnauthorized());
        mvc.perform(get(path).param("partnerId", partnerId).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isForbidden());
        mvc.perform(get(path).param("partnerId", java.util.UUID.randomUUID().toString()).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$").isEmpty());
        mvc.perform(get(path).with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$").isNotEmpty());
        mvc.perform(get(path).param("partnerId", partnerId).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].partnerId").value(partnerId))
                .andExpect(jsonPath("$[0].payableTenge").value(13500))
                .andExpect(jsonPath("$[0].clawbackTenge").value(4500))
                .andExpect(jsonPath("$[0].netTenge").value(9000));
        var day = java.time.LocalDate.now(java.time.ZoneId.of("Asia/Almaty"));
        mvc.perform(get("/api/v1/partner/team-stats?from=" + day.minusDays(1) + "&to=" + day)
                        .with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.revenueTenge").value(9000));
        assertThat(after.get("platformCommissionTenge").asInt()).isEqualTo(1000);
        for (int amount : new int[]{5, 9995}) {
            mvc.perform(post("/api/v1/control/payments/" + intentId + "/refund")
                            .with(BookingApiTest.control()).contentType("application/json")
                            .content("{\"amountTenge\":" + amount + "}"))
                    .andExpect(status().isOk());
        }
        mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.control()))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.platformCommissionTenge").value(0))
                .andExpect(jsonPath("$.partnerPayableTenge").value(0))
                .andExpect(jsonPath("$.refundedTenge").value(15000));
    }

    @Test void partnerFinanceSummarySumsOwnSettlementLegsOnly() throws Exception {
        JobFlow.Job j = completedConfirmed(42);
        JsonNode intent = body(mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                        .with(BookingApiTest.as(j.client(), "consumer")).header("Idempotency-Key", "finance-1"))
                .andExpect(status().isCreated()).andReturn());
        mvc.perform(post("/api/v1/me/payments/" + intent.get("id").asString() + "/confirm")
                        .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("succeeded"));

        // The fulfilling company sees its own ledger sums; "today" is the Asia/Almaty day of the legs.
        JsonNode own = body(mvc.perform(get("/api/v1/partner/finance/summary")
                        .with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andReturn());
        assertThat(own.get("currency").asString()).isEqualTo("KZT");
        assertThat(own.get("todayRevenueTenge").asLong()).isEqualTo(13500);
        assertThat(own.get("totalPayableTenge").asLong()).isEqualTo(13500);
        assertThat(own.get("succeededPayments").asLong()).isEqualTo(1);
        assertThat(own.get("refundedTenge").asLong()).isEqualTo(0);

        // Another company never sees this partner's money.
        JobFlow.Job other = new JobFlow(mvc).jobAtArrived(43);
        JsonNode theirs = body(mvc.perform(get("/api/v1/partner/finance/summary")
                        .with(BookingApiTest.as(other.business(), "business")))
                .andExpect(status().isOk()).andReturn());
        assertThat(theirs.get("todayRevenueTenge").asLong()).isEqualTo(0);
        assertThat(theirs.get("totalPayableTenge").asLong()).isEqualTo(0);
        assertThat(theirs.get("succeededPayments").asLong()).isEqualTo(0);

        // A business-role token without a linked company is refused, and a consumer is refused by role.
        mvc.perform(get("/api/v1/partner/finance/summary")
                        .with(BookingApiTest.as("finance-outsider", "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        mvc.perform(get("/api/v1/partner/finance/summary")
                        .with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isForbidden());
    }
}
