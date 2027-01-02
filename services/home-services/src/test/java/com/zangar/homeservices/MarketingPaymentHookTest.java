package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** A successful payment qualifies the referee's referral after commit; marketing never affects the payment itself. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000",
        "zangar.control.bootstrap-super-admins=ctl"})
class MarketingPaymentHookTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private void flag(boolean on) throws Exception {
        mvc.perform(put("/api/v1/control/marketing/flags/marketing.referrals").with(BookingApiTest.control())
                .contentType("application/json").content("{\"enabled\":" + on + "}")).andExpect(status().isOk());
    }

    private void platformFunding(boolean on) {
        jdbc.sql("UPDATE mkt_feature_flag SET enabled = :on WHERE flag_key = 'marketing.platform_funding'").param("on", on).update();
    }

    private JobFlow.Job completedConfirmed(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/start").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}")).andExpect(status().isCreated());
        JsonNode est = body(mvc.perform(get("/api/v1/me/orders/" + j.id() + "/documents/estimate")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + est.get("lines").get(0).get("id").asString() + "/approve")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        return j;
    }

    private void pay(JobFlow.Job j, String key) throws Exception {
        JsonNode intent = body(mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                .with(BookingApiTest.as(j.client(), "consumer")).header("Idempotency-Key", key)).andExpect(status().isCreated()).andReturn());
        mvc.perform(post("/api/v1/me/payments/" + intent.get("id").asString() + "/confirm")
                .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}")).andExpect(status().isOk());
    }

    private String attach(JobFlow.Job j) {
        String referrer = "referrer-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO mkt_referral (id, referrer_subject, referee_subject) VALUES (:id, :a, :b)")
                .param("id", UUID.randomUUID()).param("a", referrer).param("b", j.client()).update();
        return j.client();
    }

    private String referralStatus(String referee) {
        return jdbc.sql("SELECT status FROM mkt_referral WHERE referee_subject = :s").param("s", referee).query(String.class).single();
    }

    /** The discount is charged, spent with the payment, and returned by a full refund; commission is on what was paid. */
    @Test void anOnlinePaymentChargesTheDiscountedAmountAndAFullRefundReturnsTheDiscount() throws Exception {
        promoFlags(jdbc, false);
        String code = "PAID" + BookingApiTest.uid().replace("-", "").toUpperCase();
        java.time.OffsetDateTime now = java.time.OffsetDateTime.now();
        JobFlow.Job j = completedConfirmed(27);
        mvc.perform(post("/api/v1/partner/marketing/promos").with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                .content("{\"code\":\"" + code + "\",\"kind\":\"percent\",\"value\":10,\"startsAt\":\"" + now.minusHours(1)
                        + "\",\"endsAt\":\"" + now.plusDays(1) + "\"}")).andExpect(status().isCreated());
        String url = "/api/v1/me/marketing/orders/" + j.id() + "/promo";
        String apply = "{\"code\":\"" + code + "\"}";
        mvc.perform(post(url).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(apply)).andExpect(status().isOk());

        pay(j, "promo-" + code);

        UUID intent = jdbc.sql("SELECT id FROM payment_intent WHERE order_id = :o AND status = 'succeeded'").param("o", j.id()).query(UUID.class).single();
        assertThat(jdbc.sql("SELECT amount_tenge || ':' || discount_tenge || ':' || commission_tenge FROM payment_intent WHERE id = :i")
                .param("i", intent).query(String.class).single()).isEqualTo("13500:1500:1350");
        assertThat(promoState(j, code)).isEqualTo("redeemed:0:1500");
        mvc.perform(post(url).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(apply))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_order_paid"));
        refund(intent, 500);
        assertThat(promoState(j, code)).isEqualTo("redeemed:0:1500");
        refund(intent, 13000);
        assertThat(promoState(j, code)).isEqualTo("reversed:0:0");
    }

    private String promoState(JobFlow.Job j, String code) {
        return jdbc.sql("""
                SELECT r.status || ':' || p.reserved_tenge || ':' || p.spent_tenge FROM mkt_promo_redemption r
                JOIN mkt_promo_code p ON p.id = r.promo_id WHERE r.order_id = :o AND p.code = :c""")
                .param("o", j.id()).param("c", code).query(String.class).single();
    }

    private void refund(UUID intent, int amount) throws Exception {
        mvc.perform(post("/api/v1/control/payments/" + intent + "/refund").with(BookingApiTest.control())
                .header("Idempotency-Key", UUID.randomUUID().toString()).contentType("application/json")
                .content("{\"amountTenge\":" + amount + ",\"reason\":\"Возврат клиенту\"}")).andExpect(status().is2xxSuccessful());
    }

    @Test void successfulPaymentRewardsReferralWhenEnabled() throws Exception {
        flag(true);
        try {
            platformFunding(true);
            mvc.perform(put("/api/v1/control/marketing/referral/program").with(BookingApiTest.control()).contentType("application/json").content(
                    "{\"referrerRewardTenge\":1000,\"refereeRewardTenge\":500,\"minOrderTenge\":1000,\"maxRewardedPerReferrer\":5,\"rewardValidDays\":30}"))
                    .andExpect(status().isOk());
            JobFlow.Job j = completedConfirmed(60);
            String referee = attach(j);
            assertThat(referralStatus(referee)).isEqualTo("ATTACHED");
            pay(j, "hook-1");
            assertThat(referralStatus(referee)).isEqualTo("REWARDED");
            assertThat(jdbc.sql("SELECT count(*) FROM mkt_referral_reward r JOIN mkt_referral f ON f.id = r.referral_id WHERE f.referee_subject = :s")
                    .param("s", referee).query(Long.class).single()).isEqualTo(2L);
        } finally {
            platformFunding(false);
            flag(false);
        }
    }

    @Test void paymentSucceedsAndNothingIsRewardedWhenFlagIsOff() throws Exception {
        flag(false);
        JobFlow.Job j = completedConfirmed(55);
        String referee = attach(j);
        pay(j, "hook-2");
        assertThat(referralStatus(referee)).isEqualTo("ATTACHED");
        assertThat(jdbc.sql("SELECT status FROM payment_intent WHERE order_id = :o").param("o", j.id()).query(String.class).single())
                .isEqualTo("succeeded");
    }
}
