package com.zangar.homeservices;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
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
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Marketing & Growth: Control campaigns/promos/flags, consumer promo application, money register, limits and concurrency. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @org.junit.jupiter.api.BeforeEach void promosWithZangarMoney() {
        promoFlags(jdbc, true);
    }
    @Autowired com.zangar.homeservices.marketing.application.PromoService promoService;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private UUID partner() {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :n)").param("id", id).param("n", "MKT " + id).update();
        return id;
    }

    private UUID offer(UUID partner, String priceType, int price) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, price_type) VALUES (:id, :p, 'mkt-city', 'T', 'S', :price, 'M', :pt)")
                .param("id", id).param("p", partner).param("price", price).param("pt", priceType).update();
        return id;
    }

    private UUID order(UUID partner, UUID offer, String consumer, String priceType, int price, String status) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, price_type, price_from)
                VALUES (:id, :o, :p, :c, now() + interval '2 days', 's', '1', :st, :k, :pt, :price)""")
                .param("id", id).param("o", offer).param("p", partner).param("c", consumer).param("st", status)
                .param("k", "k-" + id).param("pt", priceType).param("price", price).update();
        return id;
    }

    private String promoJson(String code, String extra) {
        OffsetDateTime now = OffsetDateTime.now();
        return "{\"code\":\"" + code + "\",\"kind\":\"percent\",\"value\":10,\"startsAt\":\"" + now.minusHours(1) + "\",\"endsAt\":\"" + now.plusDays(1) + "\"" + extra + "}";
    }

    private JsonNode createPromo(String code, String extra) throws Exception {
        return body(mvc.perform(post("/api/v1/control/marketing/promos").with(BookingApiTest.control()).contentType("application/json")
                .content(promoJson(code, extra))).andExpect(status().isCreated()).andReturn());
    }

    private static String code() { return "T" + BookingApiTest.uid().replace("-", "").toUpperCase(); }

    @Test void marketingEndpointsAreControlOnly() throws Exception {
        for (String path : new String[] {"/overview", "/flags", "/campaigns", "/promos", "/events/catalog"}) {
            mvc.perform(get("/api/v1/control/marketing" + path)).andExpect(status().isUnauthorized());
            mvc.perform(get("/api/v1/control/marketing" + path).with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
            mvc.perform(get("/api/v1/control/marketing" + path).with(BookingApiTest.as("b", "business"))).andExpect(status().isForbidden());
            mvc.perform(get("/api/v1/control/marketing" + path).with(BookingApiTest.control())).andExpect(status().isOk());
        }
        // control role without the control audience never reaches the API
        mvc.perform(get("/api/v1/control/marketing/flags").with(BookingApiTest.as("x", "control"))).andExpect(status().isForbidden());
    }

    @Test void emptyOverviewIsHonestAboutMissingMetrics() throws Exception {
        JsonNode o = body(mvc.perform(get("/api/v1/control/marketing/overview").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(o.has("cac")).isFalse();
        List<String> missing = new ArrayList<>();
        o.get("unavailable").forEach(u -> missing.add(u.get("metric").asString()));
        assertThat(missing).contains("cac", "roas", "ltv", "retention");
        mvc.perform(get("/api/v1/control/marketing/overview?from=2026-02-01T00:00:00Z&to=2026-01-01T00:00:00Z").with(BookingApiTest.control()))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("invalid_period"));
    }

    @Test void campaignLifecycleNeedsApprovalAndIsAudited() throws Exception {
        String json = "{\"name\":\"Весна\",\"objective\":\"acquisition\",\"channel\":\"in_app_banner\",\"cities\":[\"almaty\"],"
                + "\"startsAt\":\"" + OffsetDateTime.now().plusHours(1) + "\",\"endsAt\":\"" + OffsetDateTime.now().plusDays(10) + "\","
                + "\"budgetTotalTenge\":100000,\"budgetDailyTenge\":10000}";
        JsonNode c = body(mvc.perform(post("/api/v1/control/marketing/campaigns").with(BookingApiTest.control()).contentType("application/json").content(json))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("DRAFT")).andReturn());
        String id = c.get("id").asString();
        String base = "/api/v1/control/marketing/campaigns/" + id;
        // cannot schedule or launch without approval
        mvc.perform(post(base + "/actions/schedule").with(BookingApiTest.control())).andExpect(status().isConflict());
        mvc.perform(post(base + "/approve").with(BookingApiTest.control())).andExpect(status().isConflict());
        mvc.perform(post(base + "/submit").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.approvalStatus").value("pending"));
        mvc.perform(post(base + "/approve").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.approvalStatus").value("approved"));
        mvc.perform(post(base + "/actions/launch").with(BookingApiTest.control())).andExpect(status().isConflict());
        for (String[] step : new String[][] {{"schedule", "SCHEDULED"}, {"launch", "ACTIVE"}, {"pause", "PAUSED"}, {"resume", "ACTIVE"}, {"complete", "COMPLETED"}, {"archive", "ARCHIVED"}}) {
            mvc.perform(post(base + "/actions/" + step[0]).with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.status").value(step[1]));
        }
        mvc.perform(post(base + "/actions/resume").with(BookingApiTest.control())).andExpect(status().isConflict());
        mvc.perform(post(base + "/actions/teleport").with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(put(base).with(BookingApiTest.control()).contentType("application/json").content(json)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("campaign_not_editable"));
        JsonNode hist = body(mvc.perform(get(base + "/history").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        List<String> actions = new ArrayList<>();
        hist.forEach(h -> actions.add(h.get("action").asString()));
        assertThat(actions).containsExactly("create", "submit", "approve", "schedule", "launch", "pause", "resume", "complete", "archive");
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE resource_id = :id AND action LIKE 'marketing.campaign.%'")
                .param("id", id).query(Long.class).single()).isGreaterThanOrEqualTo(8);
        // a duplicate is a fresh unapproved draft
        mvc.perform(post(base + "/duplicate").with(BookingApiTest.control())).andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("DRAFT")).andExpect(jsonPath("$.approvalStatus").value("not_submitted"));
    }

    @Test void editingADraftWithdrawsApproval() throws Exception {
        String json = "{\"name\":\"X\",\"objective\":\"retention\",\"channel\":\"push\",\"startsAt\":\"" + OffsetDateTime.now().plusHours(1)
                + "\",\"endsAt\":\"" + OffsetDateTime.now().plusDays(3) + "\"}";
        String id = body(mvc.perform(post("/api/v1/control/marketing/campaigns").with(BookingApiTest.control()).contentType("application/json").content(json))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        String base = "/api/v1/control/marketing/campaigns/" + id;
        mvc.perform(post(base + "/submit").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(post(base + "/approve").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(put(base).with(BookingApiTest.control()).contentType("application/json").content(json.replace("\"X\"", "\"Y\"")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.approvalStatus").value("not_submitted")).andExpect(jsonPath("$.name").value("Y"));
        mvc.perform(post(base + "/actions/schedule").with(BookingApiTest.control())).andExpect(status().isConflict());
    }

    @Test void invalidCampaignInputIsRejected() throws Exception {
        String bad = "{\"name\":\"\",\"objective\":\"nope\",\"channel\":\"fax\"}";
        mvc.perform(post("/api/v1/control/marketing/campaigns").with(BookingApiTest.control()).contentType("application/json").content(bad)).andExpect(status().is(400));
        String period = "{\"name\":\"X\",\"objective\":\"retention\",\"channel\":\"push\",\"startsAt\":\"" + OffsetDateTime.now().plusDays(3) + "\",\"endsAt\":\""
                + OffsetDateTime.now().plusDays(1) + "\"}";
        mvc.perform(post("/api/v1/control/marketing/campaigns").with(BookingApiTest.control()).contentType("application/json").content(period))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("invalid_period"));
        String budget = "{\"name\":\"X\",\"objective\":\"retention\",\"channel\":\"push\",\"budgetTotalTenge\":100,\"budgetDailyTenge\":200}";
        mvc.perform(post("/api/v1/control/marketing/campaigns").with(BookingApiTest.control()).contentType("application/json").content(budget))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("invalid_budget"));
    }

    @Test void promoIsAppliedOnTheServerFromTheServerPriceAndRegistersMoneyAppendOnly() throws Exception {
        UUID p = partner();
        UUID offer = offer(p, "fixed", 20_000);
        String user = "u-" + BookingApiTest.uid();
        UUID order = order(p, offer, user, "fixed", 20_000, "pending");
        String code = code();
        createPromo(code, ",\"maxDiscountTenge\":1500,\"budgetTenge\":10000");
        // quote at checkout: 10% of 20000 = 2000, capped at 1500; the client sends only the code
        mvc.perform(post("/api/v1/me/marketing/promo/quote").with(BookingApiTest.as(user, "consumer")).contentType("application/json")
                .content("{\"code\":\"" + code.toLowerCase() + "\",\"serviceId\":\"" + offer + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.discountTenge").value(1500)).andExpect(jsonPath("$.payableTenge").value(18500))
                .andExpect(jsonPath("$.indicative").value(false));
        // another user cannot touch the order
        mvc.perform(post("/api/v1/me/marketing/orders/" + order + "/promo").with(BookingApiTest.as("intruder", "consumer")).contentType("application/json")
                .content("{\"code\":\"" + code + "\"}")).andExpect(status().isNotFound());
        // price tampering fields are ignored: the amount is the stored order price
        MvcResult applied = mvc.perform(post("/api/v1/me/marketing/orders/" + order + "/promo").with(BookingApiTest.as(user, "consumer"))
                .header("Idempotency-Key", "i1").contentType("application/json").content("{\"code\":\"" + code + "\",\"orderAmountTenge\":1,\"discountTenge\":99999}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.orderAmountTenge").value(20000)).andExpect(jsonPath("$.discountTenge").value(1500)).andReturn();
        assertThat(body(applied).get("platformFundedTenge").asInt()).isEqualTo(1500);
        // replaying the same code is idempotent and does not double-count
        mvc.perform(post("/api/v1/me/marketing/orders/" + order + "/promo").with(BookingApiTest.as(user, "consumer")).contentType("application/json")
                .content("{\"code\":\"" + code + "\"}")).andExpect(status().isOk()).andExpect(jsonPath("$.discountTenge").value(1500));
        assertThat(jdbc.sql("SELECT reserved_tenge FROM mkt_promo_code WHERE code = :c").param("c", code).query(Long.class).single()).isEqualTo(1500);
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_ledger_entry l JOIN mkt_promo_code p ON p.id = l.promo_id WHERE p.code = :c").param("c", code).query(Long.class).single()).isEqualTo(1);
        // the ledger cannot be rewritten, not even by a privileged statement
        org.assertj.core.api.Assertions.assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_ledger_entry SET amount_tenge = 1").update()).hasMessageContaining("append-only");
        org.assertj.core.api.Assertions.assertThatThrownBy(() -> jdbc.sql("DELETE FROM mkt_ledger_entry").update()).hasMessageContaining("append-only");
        // removing the code returns the reservation; the history stays
        mvc.perform(delete("/api/v1/me/marketing/orders/" + order + "/promo").with(BookingApiTest.as(user, "consumer"))).andExpect(status().isNoContent());
        assertThat(jdbc.sql("SELECT reserved_tenge FROM mkt_promo_code WHERE code = :c").param("c", code).query(Long.class).single()).isZero();
        assertThat(jdbc.sql("SELECT string_agg(l.kind, ',' ORDER BY l.id) FROM mkt_ledger_entry l JOIN mkt_promo_code p ON p.id = l.promo_id WHERE p.code = :c")
                .param("c", code).query(String.class).single()).isEqualTo("reserve,release");
    }

    @Autowired com.zangar.homeservices.booking.application.BookingExpiry expiry;

    /** Every way an order closes gives the reserved discount back, so limits and the budget are not eaten by dead orders. */
    @Test void closingAnOrderReleasesItsPromoReservation() throws Exception {
        UUID p = partner();
        String business = "biz-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id) VALUES (:s, :p)").param("s", business).param("p", p).update();
        UUID offer = offer(p, "fixed", 10_000);
        String code = code();
        createPromo(code, ",\"budgetTenge\":100000");
        for (String way : new String[] {"consumer_cancel", "business_cancel", "business_decline", "control_cancel", "deadline"}) {
            String user = "u-" + BookingApiTest.uid();
            UUID order = order(p, offer, user, "fixed", 10_000, "pending");
            mvc.perform(post("/api/v1/me/marketing/orders/" + order + "/promo").with(BookingApiTest.as(user, "consumer")).contentType("application/json")
                    .content("{\"code\":\"" + code + "\"}")).andExpect(status().isOk());
            switch (way) {
                case "consumer_cancel" -> mvc.perform(post("/api/v1/booking-requests/" + order + "/cancel").with(BookingApiTest.as(user, "consumer")))
                        .andExpect(status().isOk());
                case "business_cancel" -> {
                    jdbc.sql("UPDATE booking_request SET status = 'confirmed' WHERE id = :id").param("id", order).update();
                    mvc.perform(post("/api/v1/partner/booking-requests/" + order + "/cancel").with(BookingApiTest.as(business, "business"))
                            .contentType("application/json").content("{\"reason\":\"other\"}")).andExpect(status().isOk());
                }
                case "business_decline" -> mvc.perform(post("/api/v1/partner/booking-requests/" + order + "/decline").with(BookingApiTest.as(business, "business")))
                        .andExpect(status().isOk());
                case "control_cancel" -> mvc.perform(post("/api/v1/control/booking-requests/" + order + "/cancel").with(BookingApiTest.control())
                        .header("Idempotency-Key", "cancel-" + BookingApiTest.uid()).contentType("application/json")
                        .content("{\"category\":\"other\",\"reason\":\"Duplicate order\"}")).andExpect(status().isOk());
                default -> {
                    jdbc.sql("UPDATE booking_request SET decision_deadline_at = now() - interval '1 minute' WHERE id = :id").param("id", order).update();
                    expiry.expireDueDecisions();
                }
            }
            assertThat(jdbc.sql("SELECT status FROM mkt_promo_redemption WHERE order_id = :o").param("o", order).query(String.class).single())
                    .as(way).isEqualTo("released");
            assertThat(jdbc.sql("SELECT reserved_tenge FROM mkt_promo_code WHERE code = :c").param("c", code).query(Long.class).single()).as(way).isZero();
        }
    }

    @Test void redeemAndReverseMoveSpendWithoutRewritingHistory() throws Exception {
        UUID p = partner();
        UUID offer = offer(p, "fixed", 10_000);
        String user = "u-" + BookingApiTest.uid();
        UUID order = order(p, offer, user, "fixed", 10_000, "pending");
        String code = code();
        createPromo(code, ",\"funding\":\"shared\",\"platformShareBps\":4000,\"partnerId\":\"" + p + "\",\"budgetTenge\":5000");
        mvc.perform(post("/api/v1/me/marketing/orders/" + order + "/promo").with(BookingApiTest.as(user, "consumer")).contentType("application/json")
                .content("{\"code\":\"" + code + "\"}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.discountTenge").value(1000)).andExpect(jsonPath("$.platformFundedTenge").value(400)).andExpect(jsonPath("$.partnerFundedTenge").value(600));
        promoService.redeemOrder(order);
        assertThat(jdbc.sql("SELECT reserved_tenge || ':' || spent_tenge FROM mkt_promo_code WHERE code = :c").param("c", code).query(String.class).single()).isEqualTo("0:1000");
        promoService.redeemOrder(order); // idempotent
        assertThat(jdbc.sql("SELECT spent_tenge FROM mkt_promo_code WHERE code = :c").param("c", code).query(Long.class).single()).isEqualTo(1000);
        promoService.reverseOrder(order);
        assertThat(jdbc.sql("SELECT spent_tenge FROM mkt_promo_code WHERE code = :c").param("c", code).query(Long.class).single()).isZero();
        assertThat(jdbc.sql("SELECT status FROM mkt_promo_redemption WHERE order_id = :o").param("o", order).query(String.class).single()).isEqualTo("reversed");
        // every leg is in the register: reserve(400+600) redeem(400+600) reverse(400+600)
        assertThat(jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM mkt_ledger_entry l JOIN mkt_promo_code p ON p.id = l.promo_id WHERE p.code = :c").param("c", code).query(Long.class).single()).isEqualTo(3000);
        // the partner's own promo budget is visible to Control with redemptions but no consumer identity
        String redemptions = mvc.perform(get("/api/v1/control/marketing/promos/" + jdbc.sql("SELECT id FROM mkt_promo_code WHERE code = :c").param("c", code).query(UUID.class).single() + "/redemptions")
                .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        assertThat(redemptions).doesNotContain(user).doesNotContain("consumer");
    }

    @Test void eligibilityRulesAreEnforcedOnTheServer() throws Exception {
        UUID p = partner(), other = partner();
        UUID offer = offer(p, "fixed", 10_000);
        String user = "u-" + BookingApiTest.uid();
        UUID first = order(p, offer, user, "fixed", 10_000, "pending");
        String firstOnly = code(), repeatOnly = code(), min = code(), otherPartner = code(), personal = code(), expired = code();
        createPromo(firstOnly, ",\"audienceRule\":\"first_order\"");
        createPromo(repeatOnly, ",\"audienceRule\":\"repeat_order\"");
        createPromo(min, ",\"minOrderTenge\":50000");
        createPromo(otherPartner, ",\"partnerId\":\"" + other + "\",\"funding\":\"partner\"");
        createPromo(personal, ",\"personalSubject\":\"someone-else\"");
        OffsetDateTime now = OffsetDateTime.now();
        body(mvc.perform(post("/api/v1/control/marketing/promos").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"code\":\"" + expired + "\",\"kind\":\"fixed\",\"value\":500,\"startsAt\":\"" + now.minusDays(3) + "\",\"endsAt\":\"" + now.minusDays(1) + "\"}"))
                .andExpect(status().isCreated()).andReturn());
        String url = "/api/v1/me/marketing/orders/" + first + "/promo";
        // first-order code works for a first order; repeat/min/other-partner/personal/expired do not
        mvc.perform(post(url).with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + repeatOnly + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_not_repeat_order"));
        mvc.perform(post(url).with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + min + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_min_order"));
        mvc.perform(post(url).with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + otherPartner + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_wrong_partner"));
        // a personal code of another user is indistinguishable from an unknown code (no existence oracle)
        mvc.perform(post(url).with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + personal + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_not_found"));
        mvc.perform(post(url).with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + expired + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_expired"));
        mvc.perform(post(url).with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"NOSUCHCODE\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_not_found"));
        mvc.perform(post(url).with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + firstOnly + "\"}"))
                .andExpect(status().isOk());
        // once the user has an order, the first-order code no longer applies to a new one
        UUID second = order(p, offer, user, "fixed", 10_000, "pending");
        mvc.perform(post("/api/v1/me/marketing/orders/" + second + "/promo").with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + firstOnly + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_not_first_order"));
        // rejections are counted as marketing events (promo_code_rejected)
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_event WHERE name = 'promo_code_rejected' AND props->>'reason' = 'not_repeat_order'").query(Long.class).single()).isGreaterThanOrEqualTo(1);
    }

    @Test void perUserLimitDeactivationAndGuessingProtection() throws Exception {
        UUID p = partner();
        UUID offer = offer(p, "fixed", 10_000);
        String user = "u-" + BookingApiTest.uid();
        String code = code();
        JsonNode promo = createPromo(code, "");
        UUID a = order(p, offer, user, "fixed", 10_000, "pending");
        UUID b = order(p, offer, user, "fixed", 10_000, "pending");
        mvc.perform(post("/api/v1/me/marketing/orders/" + a + "/promo").with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + code + "\"}")).andExpect(status().isOk());
        mvc.perform(post("/api/v1/me/marketing/orders/" + b + "/promo").with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + code + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_user_limit_reached"));
        // deactivation stops new use but keeps the reservation of order a
        mvc.perform(post("/api/v1/control/marketing/promos/" + promo.get("id").asString() + "/deactivate").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false));
        String other = "u-" + BookingApiTest.uid();
        UUID c = order(p, offer, other, "fixed", 10_000, "pending");
        mvc.perform(post("/api/v1/me/marketing/orders/" + c + "/promo").with(BookingApiTest.as(other, "consumer")).contentType("application/json").content("{\"code\":\"" + code + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_inactive"));
        // code guessing is rate limited per user
        String guesser = "g-" + BookingApiTest.uid();
        for (int i = 0; i < 10; i++) {
            mvc.perform(post("/api/v1/me/marketing/promo/quote").with(BookingApiTest.as(guesser, "consumer")).contentType("application/json")
                    .content("{\"code\":\"GUESS" + i + "XYZ\",\"serviceId\":\"" + offer + "\"}")).andExpect(status().is(422));
        }
        mvc.perform(post("/api/v1/me/marketing/promo/quote").with(BookingApiTest.as(guesser, "consumer")).contentType("application/json")
                .content("{\"code\":\"GUESS99XYZ\",\"serviceId\":\"" + offer + "\"}")).andExpect(status().isTooManyRequests()).andExpect(jsonPath("$.code").value("promo_rate_limited"));
    }

    @Test void fromPricedOrdersGetIndicativeQuotesButCannotReserveBeforeTheEstimate() throws Exception {
        UUID p = partner();
        UUID offer = offer(p, "from", 8_000);
        String user = "u-" + BookingApiTest.uid();
        String code = code();
        createPromo(code, "");
        mvc.perform(post("/api/v1/me/marketing/promo/quote").with(BookingApiTest.as(user, "consumer")).contentType("application/json")
                .content("{\"code\":\"" + code + "\",\"serviceId\":\"" + offer + "\"}")).andExpect(status().isOk()).andExpect(jsonPath("$.indicative").value(true)).andExpect(jsonPath("$.discountTenge").value(800));
        UUID order = order(p, offer, user, "from", 8_000, "pending");
        mvc.perform(post("/api/v1/me/marketing/orders/" + order + "/promo").with(BookingApiTest.as(user, "consumer")).contentType("application/json").content("{\"code\":\"" + code + "\"}"))
                .andExpect(status().is(422)).andExpect(jsonPath("$.code").value("promo_price_not_fixed"));
    }

    @Test void concurrentRequestsCannotExceedTheTotalLimitOrTheBudget() throws Exception {
        UUID p = partner();
        UUID offer = offer(p, "fixed", 10_000);
        String code = code();
        createPromo(code, ",\"totalLimit\":3,\"budgetTenge\":2500");
        // budget 2500 allows two 1000-tenge discounts even though the total limit is 3
        int n = 10;
        List<String> users = new ArrayList<>();
        List<UUID> orders = new ArrayList<>();
        for (int i = 0; i < n; i++) {
            String u = "u-" + BookingApiTest.uid();
            users.add(u);
            orders.add(order(p, offer, u, "fixed", 10_000, "pending"));
        }
        var pool = Executors.newFixedThreadPool(n);
        List<Future<Integer>> results = new ArrayList<>();
        for (int i = 0; i < n; i++) {
            final int k = i;
            Callable<Integer> call = () -> mvc.perform(post("/api/v1/me/marketing/orders/" + orders.get(k) + "/promo").with(BookingApiTest.as(users.get(k), "consumer"))
                    .contentType("application/json").content("{\"code\":\"" + code + "\"}")).andReturn().getResponse().getStatus();
            results.add(pool.submit(call));
        }
        int ok = 0;
        for (Future<Integer> f : results) if (f.get() == 200) ok++;
        pool.shutdown();
        assertThat(ok).isEqualTo(2);
        assertThat(jdbc.sql("SELECT reserved_tenge FROM mkt_promo_code WHERE code = :c").param("c", code).query(Long.class).single()).isEqualTo(2000);
    }

    @Test void featureFlagsFailClosedAndAreAudited() throws Exception {
        mvc.perform(put("/api/v1/control/marketing/flags/marketing.unknown").with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":true}"))
                .andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/control/marketing/flags/marketing.promo_codes").with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":false}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.enabled").value(false));
        try {
            mvc.perform(get("/api/v1/control/marketing/promos").with(BookingApiTest.control())).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("feature_disabled"));
            mvc.perform(post("/api/v1/me/marketing/promo/quote").with(BookingApiTest.as("u", "consumer")).contentType("application/json")
                    .content("{\"code\":\"ABCDE\",\"serviceId\":\"" + UUID.randomUUID() + "\"}")).andExpect(status().isNotFound());
        } finally {
            mvc.perform(put("/api/v1/control/marketing/flags/marketing.promo_codes").with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":true}"))
                    .andExpect(status().isOk());
        }
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action IN ('marketing.flag.enable', 'marketing.flag.disable')").query(Long.class).single()).isGreaterThanOrEqualTo(2);
    }

    @Test void clientEventsAreCataloguedDeduplicatedAndSanitised() throws Exception {
        String user = "u-" + BookingApiTest.uid();
        String key = "k-" + BookingApiTest.uid();
        String ev = "{\"name\":\"banner_clicked\",\"dedupeKey\":\"" + key + "\",\"props\":{\"banner\":\"b1\",\"phone\":\"+77001112233\"}}";
        mvc.perform(post("/api/v1/me/marketing/events").with(BookingApiTest.as(user, "consumer")).contentType("application/json").content(ev)).andExpect(status().isAccepted());
        mvc.perform(post("/api/v1/me/marketing/events").with(BookingApiTest.as(user, "consumer")).contentType("application/json").content(ev)).andExpect(status().isAccepted());
        // Another person sending the same key is another event.
        mvc.perform(post("/api/v1/me/marketing/events").with(BookingApiTest.as(user + "-2", "consumer")).contentType("application/json").content(ev)).andExpect(status().isAccepted());
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_event WHERE dedupe_key LIKE :k || '|%'").param("k", key).query(Long.class).single()).isEqualTo(2);
        String stored = jdbc.sql("SELECT props::text || coalesce(subject_hash, '') FROM mkt_event WHERE dedupe_key LIKE :k || '|%' LIMIT 1").param("k", key).query(String.class).single();
        assertThat(stored).contains("b1").doesNotContain("77001112233").doesNotContain(user);
        // backend-owned events cannot be forged by a client
        mvc.perform(post("/api/v1/me/marketing/events").with(BookingApiTest.as(user, "consumer")).contentType("application/json")
                .content("{\"name\":\"order_paid\",\"dedupeKey\":\"" + key + "-p\"}")).andExpect(status().is(422)).andExpect(jsonPath("$.code").value("event_not_allowed"));
        mvc.perform(get("/api/v1/control/marketing/events/catalog").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(42));
    }
}
