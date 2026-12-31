package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Referral program: no reward for registration alone, first qualifying order only, caps, anti-abuse, revoke, RBAC and flag gating. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingReferralTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @org.junit.jupiter.api.BeforeEach void promosWithZangarMoney() {
        promoFlags(jdbc, true);
    }

    private static final String ME = "/api/v1/me/marketing/referral";
    private static final String CTL = "/api/v1/control/marketing";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private void flag(boolean on) throws Exception {
        mvc.perform(put(CTL + "/flags/marketing.referrals").with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":" + on + "}"))
                .andExpect(status().isOk());
    }

    private void program(long referrer, long referee, long min, int cap, int expected) throws Exception {
        mvc.perform(put(CTL + "/referral/program").with(BookingApiTest.control()).contentType("application/json").content(
                "{\"referrerRewardTenge\":" + referrer + ",\"refereeRewardTenge\":" + referee + ",\"minOrderTenge\":" + min
                        + ",\"maxRewardedPerReferrer\":" + cap + ",\"rewardValidDays\":30}")).andExpect(status().is(expected));
    }

    private UUID partner() {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :n)").param("id", id).param("n", "REF " + id).update();
        return id;
    }

    private UUID order(String consumer, String status, int price) {
        UUID partner = partner();
        UUID offer = UUID.randomUUID();
        jdbc.sql("INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, price_type) VALUES (:id, :p, 'ref-city', 'T', 'S', :price, 'M', 'fixed')")
                .param("id", offer).param("p", partner).param("price", price).update();
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, price_type, price_from)
                VALUES (:id, :o, :p, :c, now() + interval '2 days', 's', '1', :st, :k, 'fixed', :price)""")
                .param("id", id).param("o", offer).param("p", partner).param("c", consumer).param("st", status).param("k", "k-" + id).param("price", price).update();
        return id;
    }

    private String code(String subject) throws Exception {
        return body(mvc.perform(get(ME).with(BookingApiTest.as(subject, "consumer"))).andExpect(status().isOk()).andReturn()).get("code").asText();
    }

    private void attach(String subject, String code, int expected) throws Exception {
        mvc.perform(post(ME + "/attach").with(BookingApiTest.as(subject, "consumer")).contentType("application/json").content("{\"code\":\"" + code + "\"}"))
                .andExpect(status().is(expected));
    }

    private String qualify(UUID orderId) throws Exception {
        return body(mvc.perform(post(CTL + "/referrals/qualify").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"orderId\":\"" + orderId + "\"}")).andExpect(status().isOk()).andReturn()).get("result").asText();
    }

    private long rewards(String referee) {
        return jdbc.sql("SELECT count(*) FROM mkt_referral_reward r JOIN mkt_referral f ON f.id = r.referral_id WHERE f.referee_subject = :s")
                .param("s", referee).query(Long.class).single();
    }

    @Test
    void gatedByFlagAndRole() throws Exception {
        mvc.perform(get(ME).with(BookingApiTest.as("x", "consumer"))).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("feature_disabled"));
        mvc.perform(get(ME).with(BookingApiTest.as("x", "business"))).andExpect(status().isForbidden());
        mvc.perform(get(CTL + "/referral/program").with(BookingApiTest.as("x", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(CTL + "/referrals")).andExpect(status().isUnauthorized());
    }

    @Test
    void programValidationRejectsRewardsAboveTheUnlockingOrder() throws Exception {
        program(1000, 500, 800, 5, 422);
        program(-1, 0, 0, 5, 400);
        program(1000, 500, 5000, 0, 400);
    }

    @Test
    void registrationAloneEarnsNothingAndTheFirstQualifyingOrderRewardsBothOnce() throws Exception {
        flag(true);
        try {
            program(1000, 500, 5000, 10, 200);
            String a = "refA-" + BookingApiTest.uid(), b = "refB-" + BookingApiTest.uid();
            String codeA = code(a);
            assertThat(code(a)).isEqualTo(codeA); // stable
            attach(b, codeA, 204);
            attach(b, codeA, 422);                       // already attached
            attach(a, codeA, 422);                       // own code
            attach("someone-" + BookingApiTest.uid(), "ZZZZZZZZ", 422); // unknown
            assertThat(rewards(b)).isZero();
            UUID pending = order(b, "pending", 20_000);
            assertThat(qualify(pending)).isEqualTo("order_not_completed");
            assertThat(rewards(b)).isZero();
            UUID done = order(b, "completed", 20_000);
            assertThat(qualify(done)).isEqualTo("rewarded");
            assertThat(rewards(b)).isEqualTo(2L);
            assertThat(qualify(done)).isEqualTo("already_rewarded");
            assertThat(rewards(b)).isEqualTo(2L);
            assertThat(jdbc.sql("""
                    SELECT count(*) FROM mkt_referral_reward r JOIN mkt_promo_code p ON p.id = r.promo_id JOIN mkt_referral f ON f.id = r.referral_id
                    WHERE f.referee_subject = :b AND p.personal_subject = r.beneficiary AND p.total_limit = 1 AND p.budget_tenge = r.amount_tenge AND p.funding = 'platform'
                    """).param("b", b).query(Long.class).single()).isEqualTo(2L);
            mvc.perform(get(ME).with(BookingApiTest.as(a, "consumer"))).andExpect(jsonPath("$.rewarded").value(1));
            // revoke: unused reward codes are deactivated, rows and history stay
            String refId = jdbc.sql("SELECT id::text FROM mkt_referral WHERE referee_subject = :b").param("b", b).query(String.class).single();
            mvc.perform(post(CTL + "/referrals/" + refId + "/revoke").with(BookingApiTest.control()).contentType("application/json").content("{\"reason\":\"fraud\"}"))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("REVOKED"));
            assertThat(jdbc.sql("SELECT count(*) FROM mkt_referral_reward r JOIN mkt_promo_code p ON p.id = r.promo_id JOIN mkt_referral f ON f.id = r.referral_id WHERE f.referee_subject = :b AND p.active")
                    .param("b", b).query(Long.class).single()).isZero();
            mvc.perform(post(CTL + "/referrals/" + refId + "/revoke").with(BookingApiTest.control()).contentType("application/json").content("{\"reason\":\"again\"}"))
                    .andExpect(status().isConflict());
            assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_referral_reward SET amount_tenge = 1").update()).hasMessageContaining("append-only");
        } finally {
            program(0, 0, 0, 10, 200);
            flag(false);
        }
    }

    @Test
    void belowMinimumNotFirstOrderAndExistingCustomersGetNothing() throws Exception {
        flag(true);
        try {
            program(1000, 500, 5000, 10, 200);
            String a = "refA-" + BookingApiTest.uid();
            String codeA = code(a);
            String c = "refC-" + BookingApiTest.uid();
            attach(c, codeA, 204);
            assertThat(qualify(order(c, "completed", 3_000))).isEqualTo("order_below_minimum");
            assertThat(rewards(c)).isZero();
            String e = "refE-" + BookingApiTest.uid();
            attach(e, codeA, 204);
            order(e, "completed", 20_000);
            UUID second = order(e, "completed", 20_000);
            assertThat(qualify(second)).isEqualTo("not_first_completed_order");
            assertThat(rewards(e)).isZero();
            String d = "refD-" + BookingApiTest.uid();
            order(d, "completed", 20_000);
            attach(d, codeA, 422); // not a new customer
            assertThat(qualify(order("nobody-" + BookingApiTest.uid(), "completed", 20_000))).isEqualTo("no_referral");
        } finally {
            program(0, 0, 0, 10, 200);
            flag(false);
        }
    }

    @Test
    void referrerCapStopsFurtherRewards() throws Exception {
        flag(true);
        try {
            program(1000, 0, 0, 1, 200);
            String a = "refA-" + BookingApiTest.uid();
            String codeA = code(a);
            String b1 = "refB1-" + BookingApiTest.uid(), b2 = "refB2-" + BookingApiTest.uid();
            attach(b1, codeA, 204);
            attach(b2, codeA, 204);
            assertThat(qualify(order(b1, "completed", 10_000))).isEqualTo("rewarded");
            assertThat(rewards(b1)).isEqualTo(1L); // referee reward is 0, so only the referrer's code exists
            assertThat(qualify(order(b2, "completed", 10_000))).isEqualTo("referrer_cap_reached");
            assertThat(rewards(b2)).isZero();
        } finally {
            program(0, 0, 0, 10, 200);
            flag(false);
        }
    }
}
