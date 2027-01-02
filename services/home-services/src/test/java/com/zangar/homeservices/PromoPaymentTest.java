package com.zangar.homeservices;

import java.time.OffsetDateTime;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * A promo code reduces what the order costs (marketing matrix 4.3a): every payment, view and register uses the server's
 * discounted amount, the discount is spent with the payment and returns with a full refund.
 */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=direct", "zangar.payments.commission-bps=1000"})
class PromoPaymentTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @BeforeEach void promoCodesOn() {
        promoFlags(jdbc, false);
    }

    private JsonNode send(MockHttpServletRequestBuilder request, int expected) throws Exception {
        var response = mvc.perform(request).andReturn().getResponse();
        String text = response.getContentAsString();
        assertThat(response.getStatus()).as(text).isEqualTo(expected);
        return text.isEmpty() ? null : BookingApiTest.JSON.readTree(text);
    }

    private static RequestPostProcessor client(JobFlow.Job j) { return BookingApiTest.as(j.client(), "consumer"); }

    private static RequestPostProcessor business(JobFlow.Job j) { return BookingApiTest.as(j.business(), "business"); }

    private static RequestPostProcessor pro(JobFlow.Job j) { return BookingApiTest.as(j.pro(), "pro"); }

    private static MockHttpServletRequestBuilder json(MockHttpServletRequestBuilder request, String body) {
        return request.contentType("application/json").content(body);
    }

    private static String newCode() { return "P" + BookingApiTest.uid().replace("-", "").toUpperCase(); }

    /** A code the order's own company funds, created by that company. */
    private String code(JobFlow.Job j, String extra) throws Exception {
        String code = newCode();
        OffsetDateTime now = OffsetDateTime.now();
        send(json(post("/api/v1/partner/marketing/promos"), "{\"code\":\"" + code + "\",\"kind\":\"percent\",\"value\":10,\"startsAt\":\""
                + now.minusHours(1) + "\",\"endsAt\":\"" + now.plusDays(1) + "\"" + extra + "}").with(business(j)), 201);
        return code;
    }

    private JsonNode apply(JobFlow.Job j, String code, int expected) throws Exception {
        return send(json(post("/api/v1/me/marketing/orders/" + j.id() + "/promo"), "{\"code\":\"" + code + "\"}").with(client(j)), expected);
    }

    private JobFlow.Job started(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        send(post("/api/v1/pro/jobs/" + j.id() + "/start").with(pro(j)), 200);
        return j;
    }

    private void approveEstimate(JobFlow.Job j, int amount) throws Exception {
        String id = send(json(post("/api/v1/pro/jobs/" + j.id() + "/estimates"),
                "{\"kind\":\"estimate\",\"title\":\"Работа\",\"amountTenge\":" + amount + "}").with(pro(j)), 201).get("id").asString();
        send(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + id + "/approve").with(client(j)), 200);
    }

    /** The test service is priced "from"; a code needs an agreed price. */
    private void fixedPrice(JobFlow.Job j) {
        jdbc.sql("UPDATE booking_request SET price_type = 'fixed' WHERE id = :i").param("i", j.id()).update();
    }

    private void complete(JobFlow.Job j) throws Exception {
        send(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(pro(j)), 200);
        send(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion").with(client(j)), 200);
    }

    private JsonNode options(JobFlow.Job j) throws Exception {
        return send(get("/api/v1/me/orders/" + j.id() + "/payment-options").with(client(j)), 200);
    }

    private JsonNode chooseCash(JobFlow.Job j) throws Exception {
        return send(json(post("/api/v1/me/orders/" + j.id() + "/payment-intents"), "{\"method\":\"cash\"}")
                .header("Idempotency-Key", "pp-" + BookingApiTest.uid()).with(client(j)), 201);
    }

    private String totals(String code) {
        return jdbc.sql("SELECT reserved_tenge || ':' || spent_tenge FROM mkt_promo_code WHERE code = :c").param("c", code)
                .query(String.class).single();
    }

    private String redemption(JobFlow.Job j) {
        return jdbc.sql("SELECT status FROM mkt_promo_redemption WHERE order_id = :o ORDER BY created_at DESC LIMIT 1").param("o", j.id())
                .query(String.class).single();
    }

    private void giveBack(JobFlow.Job j, String intent, int amount) throws Exception {
        String id = send(json(post("/api/v1/partner/payments/" + intent + "/returns"),
                "{\"amountTenge\":" + amount + ",\"reason\":\"Возврат\",\"method\":\"cash\"}")
                .header("Idempotency-Key", UUID.randomUUID().toString()).with(business(j)), 200).get("id").asString();
        send(post("/api/v1/me/payments/" + intent + "/returns/" + id + "/confirm").with(client(j)), 200);
    }

    @Test void directPaymentIsDiscountedEverywhereAndTheDiscountFollowsTheMoney() throws Exception {
        JobFlow.Job j = started(31);
        approveEstimate(j, 15000);
        complete(j);
        String code = code(j, ",\"budgetTenge\":100000");
        // A payment opened for the full price is cancelled when the code is applied.
        String full = chooseCash(j).get("id").asString();
        apply(j, code, 200);
        assertThat(jdbc.sql("SELECT status FROM payment_intent WHERE id = :i").param("i", UUID.fromString(full)).query(String.class).single())
                .isEqualTo("cancelled");
        assertThat(totals(code)).isEqualTo("1500:0");

        JsonNode options = options(j);
        assertThat(options.get("amountTenge").asInt()).isEqualTo(13500);
        assertThat(options.get("grossTenge").asInt()).isEqualTo(15000);
        assertThat(options.get("discountTenge").asInt()).isEqualTo(1500);
        assertThat(options.get("promoCode").asString()).isEqualTo(code);
        assertThat(options.get("promoCodes").asBoolean()).isTrue();

        JsonNode intent = chooseCash(j);
        String id = intent.get("id").asString();
        assertThat(intent.get("amountTenge").asInt()).isEqualTo(13500);
        assertThat(intent.get("discountTenge").asInt()).isEqualTo(1500);
        send(post("/api/v1/me/payments/" + id + "/claim").with(client(j)), 200);
        // Once the customer says they paid, the discount is fixed.
        send(delete("/api/v1/me/marketing/orders/" + j.id() + "/promo").with(client(j)), 409);

        for (var view : new MockHttpServletRequestBuilder[] {get("/api/v1/partner/orders/" + j.id() + "/payment").with(business(j)),
                get("/api/v1/pro/jobs/" + j.id() + "/payment").with(pro(j))}) {
            JsonNode seen = send(view, 200);
            assertThat(seen.get("amountTenge").asInt()).isEqualTo(13500);
            assertThat(seen.get("grossTenge").asInt()).isEqualTo(15000);
            assertThat(seen.get("discountTenge").asInt()).isEqualTo(1500);
        }
        String confirm = "/api/v1/partner/orders/" + j.id() + "/payment/confirm";
        send(json(post(confirm), "{\"amountTenge\":15000,\"method\":\"cash\"}").with(business(j)), 409);
        send(json(post(confirm), "{\"amountTenge\":13500,\"method\":\"cash\"}").with(business(j)), 200);
        send(json(post(confirm), "{\"amountTenge\":13500,\"method\":\"cash\"}").with(business(j)), 200);
        assertThat(redemption(j)).isEqualTo("redeemed");
        assertThat(totals(code)).isEqualTo("0:1500");

        // A partial return leaves the discount spent; returning the rest of what was paid gives it back.
        giveBack(j, id, 500);
        assertThat(totals(code)).isEqualTo("0:1500");
        giveBack(j, id, 13000);
        assertThat(redemption(j)).isEqualTo("reversed");
        assertThat(totals(code)).isEqualTo("0:0");
        // The paid order still says what was charged.
        assertThat(options(j).get("discountTenge").asInt()).isEqualTo(1500);
        assertThat(send(get("/api/v1/me/orders/" + j.id()).with(client(j)), 200).get("card").get("discountTenge").asInt()).isEqualTo(1500);
        apply(j, code, 422);
    }

    @Test void anApprovedEstimateRepricesTheDiscountWithinTheCapAndTheBudget() throws Exception {
        JobFlow.Job j = started(32);
        String code = code(j, ",\"budgetTenge\":1200");
        fixedPrice(j);
        assertThat(apply(j, code, 200).get("discountTenge").asInt()).isEqualTo(800);
        approveEstimate(j, 15000);
        // 10% of 15000 is 1500, but only 1200 of budget exists.
        assertThat(totals(code)).isEqualTo("1200:0");
        complete(j);
        assertThat(options(j).get("amountTenge").asInt()).isEqualTo(13800);
        assertThat(jdbc.sql("""
                SELECT coalesce(sum(CASE l.kind WHEN 'reserve' THEN l.amount_tenge ELSE -l.amount_tenge END), 0)
                FROM mkt_ledger_entry l JOIN mkt_promo_code p ON p.id = l.promo_id WHERE p.code = :c""")
                .param("c", code).query(Long.class).single()).isEqualTo(1200);

        // A new value below the code's minimum releases it.
        JobFlow.Job small = started(33);
        String minimum = code(small, ",\"minOrderTenge\":5000");
        fixedPrice(small);
        apply(small, minimum, 200);
        approveEstimate(small, 3000);
        assertThat(redemption(small)).isEqualTo("released");
        assertThat(totals(minimum)).isEqualTo("0:0");
    }

    @Test void zangarMoneyIsRefusedWhileItsFlagIsOff() throws Exception {
        JobFlow.Job j = started(34);
        fixedPrice(j);
        UUID partner = jdbc.sql("SELECT partner_id FROM booking_request WHERE id = :i").param("i", j.id()).query(UUID.class).single();
        OffsetDateTime now = OffsetDateTime.now();
        String base = "\"kind\":\"percent\",\"value\":10,\"partnerId\":\"" + partner + "\",\"startsAt\":\"" + now.minusHours(1)
                + "\",\"endsAt\":\"" + now.plusDays(1) + "\"";
        for (String funding : new String[] {"ZANGAR", "SHARED", "platform", "shared"}) {
            JsonNode refused = send(json(post("/api/v1/control/marketing/promos"),
                    "{\"code\":\"" + newCode() + "\",\"funding\":\"" + funding + "\"," + base + "}").with(BookingApiTest.control()), 422);
            assertThat(refused.get("code").asString()).isEqualTo("promo_funding_disabled");
        }
        String code = newCode();
        JsonNode created = send(json(post("/api/v1/control/marketing/promos"),
                "{\"code\":\"" + code + "\",\"funding\":\"BUSINESS\"," + base + "}").with(BookingApiTest.control()), 201);
        assertThat(created.get("fundingSource").asString()).isEqualTo("BUSINESS");
        // A platform code left from before is not honoured either.
        jdbc.sql("UPDATE mkt_promo_code SET funding = 'platform', platform_share_bps = 10000 WHERE code = :c").param("c", code).update();
        assertThat(apply(j, code, 422).get("code").asString()).isEqualTo("promo_funding_disabled");
    }

    @Test void concurrentApplicationsNeverExceedTheBudget() throws Exception {
        JobFlow.Job first = started(35);
        String code = code(first, ",\"budgetTenge\":800,\"perUserLimit\":5");
        fixedPrice(first);
        UUID second = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, price_type, price_from)
                SELECT :id, offer_id, partner_id, consumer_subject, slot_start + interval '30 days', 's', '1', 'pending', :k, price_type, price_from
                FROM booking_request WHERE id = :o""").param("id", second).param("k", "k-" + second).param("o", first.id()).update();
        var pool = Executors.newFixedThreadPool(2);
        try {
            var results = pool.invokeAll(java.util.List.of(first.id(), second).stream().map(order -> (Callable<Integer>) () ->
                    mvc.perform(json(post("/api/v1/me/marketing/orders/" + order + "/promo"), "{\"code\":\"" + code + "\"}").with(client(first)))
                            .andReturn().getResponse().getStatus()).toList());
            assertThat(results.stream().map(f -> {
                try { return f.get(); } catch (Exception e) { throw new IllegalStateException(e); }
            }).toList()).containsExactlyInAnyOrder(200, 422);
        } finally {
            pool.shutdown();
        }
        assertThat(totals(code)).isEqualTo("800:0");
    }
}
