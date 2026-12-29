package com.zangar.homeservices;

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
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Sandbox settlement: commission is snapshot from bps config, success records payable+commission
 *  legs, a refund claws back the partner leg (the commission leg follows the current contract). */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class PaymentsSettlementTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    @Test
    @org.springframework.transaction.annotation.Transactional
    void tariffPrecedenceAndSnapshot() throws Exception {
        var job = completedConfirmed(47);
        var order = java.util.UUID.fromString(job.id().toString());
        String endpoint = "/api/v1/control/payments/rules";
        var admin = org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt()
                .jwt(j -> j.subject("finance").audience(java.util.List.of("zangar-api","zangar-control-api"))
                        .claim("roles", java.util.List.of("control","finance_admin")))
                .authorities(new org.springframework.security.core.authority.SimpleGrantedAuthority("ROLE_control"));
        jdbc.sql("""
                INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES ('finance', 'Finance', 'finance', 'seed')
                ON CONFLICT (subject) DO NOTHING
                """).update();
        var data = jdbc.sql("""
                SELECT b.partner_id, o.city, o.id FROM booking_request b JOIN service_offer o ON o.id=b.offer_id
                WHERE b.id=:id
                """).param("id", order).query().singleRow();
        var category = jdbc.sql("SELECT id FROM service_category LIMIT 1").query(java.util.UUID.class).single();
        jdbc.sql("UPDATE service_offer SET category_id=:category WHERE id=:id")
                .param("category", category).param("id", data.get("id")).update();
        int bps = 0;
        for (String tier : java.util.List.of("global","home-services","city","category","partner","promo","grace")) {
            var fields = new java.util.HashMap<String,Object>();
            fields.put("tier", tier);
            fields.put("requestId", java.util.UUID.randomUUID());
            fields.put("startsAt", "2020-01-01T00:00:00Z");
            fields.put("endsAt", "2099-01-01T00:00:00Z");
            fields.put("enabled", true);
            fields.put("reason", "integration test");
            bps = tier.equals("grace") ? 0 : bps + 100;
            fields.put("bps", bps);
            if (tier.equals("partner")) fields.put("partnerId", data.get("partner_id"));
            if (tier.equals("city")) fields.put("city", data.get("city"));
            if (tier.equals("category")) fields.put("categoryId", category);
            var request = BookingApiTest.JSON.writeValueAsString(fields);
            mvc.perform(post(endpoint).with(BookingApiTest.control()).contentType("application/json").content(request))
                    .andExpect(status().isForbidden());
            mvc.perform(post(endpoint).with(admin).contentType("application/json").content(request))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.actor").value("finance"));
            var intent = body(mvc.perform(post("/api/v1/me/orders/" + order + "/payment-intents")
                            .with(BookingApiTest.as(job.client(), "consumer")).header("Idempotency-Key", tier))
                    .andExpect(status().isCreated()).andReturn());
            assertThat(jdbc.sql("SELECT commission_bps FROM payment_intent WHERE id=:id")
                    .param("id", java.util.UUID.fromString(intent.get("id").asString())).query(Integer.class).single())
                    .isEqualTo(bps);
            mvc.perform(post("/api/v1/me/payments/" + intent.get("id").asString() + "/cancel")
                    .with(BookingApiTest.as(job.client(),"consumer"))).andExpect(status().isOk());
        }
        assertThat(jdbc.sql("SELECT commission_bps FROM payment_intent WHERE order_id=:id AND idempotency_key='partner'")
                .param("id",order).query(Integer.class).single()).isEqualTo(500);
    }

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

    @Test void legacyReversalPreservesHistoricalFee() throws Exception {
        JobFlow.Job job = completedConfirmed(48);
        var id = java.util.UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO payment_intent(id,order_id,consumer_subject,provider,provider_ref,
                                           amount_tenge,commission_tenge,status)
                VALUES (:id,:order,:subject,'mock',:ref,15000,1050,'processing')
                """).param("id",id).param("order",java.util.UUID.fromString(job.id().toString()))
                .param("subject",job.client()).param("ref","mock_"+id).update();
        mvc.perform(post("/api/v1/me/payments/" + id + "/confirm")
                        .with(BookingApiTest.as(job.client(),"consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.commissionTenge").value(0));
        mvc.perform(post("/api/v1/control/payments/" + id + "/refund").with(BookingApiTest.control()))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/control/payments/" + id + "/settlement").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.partnerPayableTenge").value(0))
                .andExpect(jsonPath("$.platformCommissionTenge").value(1050));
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
        assertThat(own.get("todayAverageTenge").asInt()).isEqualTo(15000);
        var totals = body(mvc.perform(get("/api/v1/control/payments/totals").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andReturn());
        assertThat(totals.get("retainedTenge").asLong())
                .isEqualTo(totals.get("gmvTenge").asLong() - totals.get("refundsTenge").asLong());
        assertThat(own.get("totalPayableTenge").asLong()).isEqualTo(13500);
        assertThat(own.get("succeededPayments").asLong()).isEqualTo(1);
        assertThat(own.get("refundedTenge").asLong()).isEqualTo(0);

        var day = java.time.LocalDate.now(java.time.ZoneId.of("Asia/Almaty"));
        String report = "/api/v1/partner/finance/report?from=" + day.minusDays(1) + "&to=" + day;
        mvc.perform(get(report).with(BookingApiTest.as(j.business(),"business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.gmvTenge").value(15000))
                .andExpect(jsonPath("$.commissionTenge").value(1500))
                .andExpect(jsonPath("$.payableTenge").value(13500))
                .andExpect(jsonPath("$.discrepancies").value(0))
                .andExpect(jsonPath("$.orders[0].bps").value(1000))
                .andExpect(jsonPath("$.currentTerms[0].bps").value(1000));
        mvc.perform(get(report).with(BookingApiTest.as(j.pro(),"pro"))).andExpect(status().isForbidden());

        // Another company never sees this partner's money.
        JobFlow.Job other = new JobFlow(mvc).jobAtArrived(43);
        mvc.perform(get(report).param("partnerId", "ignored").with(BookingApiTest.as(other.business(),"business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.orders").isEmpty());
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
