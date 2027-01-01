package com.zangar.homeservices;

import com.zangar.homeservices.payments.domain.OrderPaid;
import java.time.OffsetDateTime;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Growth analytics, the company-side marketing API and the backend event emitters. Each test works in its own city. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingAnalyticsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final String CONTROL = "/api/v1/control/marketing/analytics";
    private static final String PARTNER = "/api/v1/partner/marketing";
    private static final String JSON = "application/json";

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @org.junit.jupiter.api.BeforeEach void promosWithZangarMoney() {
        promoFlags(jdbc, true);
    }

    private record Company(UUID id, UUID offer, String city, String owner) {}

    private static String city() {
        return "an-" + UUID.randomUUID().toString().replaceAll("[^a-f]", "") + "x";
    }

    private Company company(String city) throws Exception {
        jdbc.sql("INSERT INTO city(slug, name_ru, name_kk, name_en) VALUES (:s, :s, :s, :s) ON CONFLICT DO NOTHING").param("s", city).update();
        String owner = "own-" + BookingApiTest.uid();
        UUID partner = UUID.fromString(body(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType(JSON)
                .content("{\"name\":\"A " + owner + "\",\"memberSubject\":\"" + owner + "\"}")).andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString()).get("id").asString());
        UUID offer = UUID.fromString(body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(owner, "business")).contentType(JSON)
                .content("""
                        {"city":"%s","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}""".formatted(city)))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString());
        return new Company(partner, offer, city, owner);
    }

    private static JsonNode body(String s) throws Exception { return BookingApiTest.JSON.readTree(s); }

    /** A stored order, as far as analytics reads it. */
    private UUID order(Company c, String consumer, String status, int daysAgo) {
        UUID id = UUID.randomUUID();
        OffsetDateTime at = OffsetDateTime.now().minusDays(daysAgo).minusMinutes(5);
        jdbc.sql("""
                INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status,
                    idempotency_key, created_at, updated_at, completed_at, price_type, price_from, slot_minutes)
                VALUES (:id, :offer, :partner, :s, :slot, 'x', '1', :st, :key, :at, :at, :done, 'fixed', 8000, 60)""")
                .param("id", id).param("offer", c.offer()).param("partner", c.id()).param("s", consumer)
                .param("slot", at.plusDays(400).plusSeconds(Math.abs(id.hashCode() % 1_000_000))).param("st", status)
                .param("key", id.toString()).param("at", at).param("done", "completed".equals(status) ? at : null).update();
        return id;
    }

    private void directPayment(UUID order) {
        jdbc.sql("""
                INSERT INTO payment_intent (id, order_id, consumer_subject, provider, amount_tenge, status, mode, method,
                    commission_tenge, commission_bps, pricing_model, settlement_partner_id, confirmed_at, confirmed_by, confirmed_by_role)
                SELECT gen_random_uuid(), id, consumer_subject, 'direct', 8000, 'succeeded', 'direct', 'cash', 0, 0, 2, partner_id,
                    current_timestamp - interval '1 minute', 'biz', 'business' FROM booking_request WHERE id = :o""")
                .param("o", order).update();
    }

    private JsonNode control(String path, String city) throws Exception {
        return body(mvc.perform(get(CONTROL + path).param("city", city).with(BookingApiTest.control())).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString());
    }

    private JsonNode partner(String path, String who) throws Exception {
        return body(mvc.perform(get(PARTNER + path).with(BookingApiTest.as(who, "business"))).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString());
    }

    private static JsonNode named(JsonNode array, String key) {
        for (JsonNode n : array) if (n.get(n.has("key") ? "key" : "metric").asString().equals(key)) return n;
        throw new AssertionError("no " + key + " in " + array);
    }

    @Test void smallGroupsAreSuppressed() throws Exception {
        Company c = company(city());
        for (int i = 0; i < 4; i++) order(c, "s-" + BookingApiTest.uid(), "completed", 1);

        JsonNode created = named(named(control("/funnels", c.city()).get("funnels"), "client_orders").get("steps"), "order_created");
        assertThat(created.get("records").isNull()).isTrue();
        assertThat(created.get("people").isNull()).isTrue();
        JsonNode revenue = control("/revenue", c.city());
        assertThat(revenue.get("statedServiceValue").get("valueTenge").isNull()).isTrue();
        JsonNode summary = control("/summary", c.city());
        assertThat(summary.get("repeat").get("customers").isNull()).isTrue();
        assertThat(summary.get("activeCustomers").get("asOf").asString()).isNotEmpty();
        assertThat(control("/supply-demand", c.city()).get("cities").get(0).get("orders").isNull()).isTrue();
        assertThat(control("/retention", c.city()).get("cohorts").get(0).get("size").isNull()).isTrue();
        assertThat(partner("/stats", c.owner()).get("acquisition").get("customers").isNull()).isTrue();
    }

    @Test void figuresComeFromOrdersAndKeepValuePaymentsAndRevenueApart() throws Exception {
        Company c = company(city());
        for (int i = 0; i < 10; i++) {
            String s = "f-" + BookingApiTest.uid();
            UUID first = order(c, s, "completed", 1);
            if (i < 6) directPayment(first);
            if (i < 5) order(c, s, "completed", 2);
        }

        JsonNode orders = named(control("/funnels", c.city()).get("funnels"), "client_orders").get("steps");
        assertThat(named(orders, "order_created").get("records").asLong()).isEqualTo(15);
        assertThat(named(orders, "order_completed").get("people").asLong()).isEqualTo(10);
        assertThat(named(orders, "order_paid").get("records").asLong()).isEqualTo(6);

        JsonNode summary = control("/summary", c.city());
        assertThat(summary.get("repeat").get("rateBps").asLong()).isEqualTo(5000);
        for (String metric : new String[] {"cac", "cpa", "roas", "cpi", "ltv", "ctr", "timeToFirstOrder"}) {
            assertThat(named(summary.get("unavailable"), metric).get("reason").asString()).isNotEmpty();
        }

        JsonNode revenue = control("/revenue", c.city());
        assertThat(revenue.get("statedServiceValue").get("valueTenge").asLong()).isEqualTo(15 * 8000);
        assertThat(revenue.get("confirmedPayments").get("amountTenge").asLong()).isEqualTo(6 * 8000);
        assertThat(revenue.get("confirmedPaymentsByMode").get(0).get("mode").asString()).isEqualTo("direct");
        assertThat(revenue.get("platformRevenueTenge").asLong()).isZero();

        JsonNode city = control("/supply-demand", c.city()).get("cities").get(0);
        assertThat(city.get("orders").asLong()).isEqualTo(15);
        assertThat(city.get("activeOffers").asLong()).isEqualTo(1);
        assertThat(control("/retention", c.city()).get("cohorts").size()).isPositive();

        mvc.perform(get(CONTROL + "/funnels").param("city", "No Such").with(BookingApiTest.control()))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_city"));
        mvc.perform(get(CONTROL + "/summary").with(BookingApiTest.as("b", "business"))).andExpect(status().isForbidden());
    }

    @Test void aCompanySeesOnlyItsOwnFiguresAndCodes() throws Exception {
        String city = city();
        Company a = company(city);
        Company b = company(city);
        for (int i = 0; i < 6; i++) order(a, "a-" + BookingApiTest.uid(), "completed", 1);
        for (int i = 0; i < 9; i++) order(b, "b-" + BookingApiTest.uid(), "pending", 1);

        JsonNode mine = partner("/stats", a.owner());
        assertThat(mine.get("orders").get("created").asLong()).isEqualTo(6);
        assertThat(mine.get("acquisition").get("newCustomers").asLong()).isEqualTo(6);
        assertThat(mine.get("money").get("statedServiceValueTenge").asLong()).isEqualTo(48_000);
        assertThat(partner("/stats", b.owner()).get("orders").get("created").asLong()).isEqualTo(9);

        String code = "PB" + BookingApiTest.uid().replace("-", "").toUpperCase();
        String id = body(create(b.owner(), code, ",\"funding\":\"platform\",\"partnerId\":\"" + a.id() + "\"", 201)).get("id").asString();
        JsonNode stored = partner("/promos", b.owner()).get(0);
        assertThat(stored.get("funding").asString()).isEqualTo("partner");
        assertThat(stored.get("platformShareBps").asLong()).isZero();
        assertThat(stored.get("partnerId").asString()).isEqualTo(b.id().toString());

        assertThat(partner("/promos", a.owner()).size()).isZero();
        mvc.perform(get(PARTNER + "/promos/" + id + "/redemptions").with(BookingApiTest.as(a.owner(), "business")))
                .andExpect(status().isNotFound());
        mvc.perform(post(PARTNER + "/promos/" + id + "/deactivate").with(BookingApiTest.as(a.owner(), "business")))
                .andExpect(status().isNotFound());
        assertThat(partner("/promos/" + id + "/redemptions", b.owner()).size()).isZero();
        mvc.perform(post(PARTNER + "/promos/" + id + "/deactivate").with(BookingApiTest.as(b.owner(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false));
    }

    private String create(String who, String code, String extra, int expected) throws Exception {
        OffsetDateTime now = OffsetDateTime.now();
        return mvc.perform(post(PARTNER + "/promos").with(BookingApiTest.as(who, "business")).contentType(JSON)
                        .content("{\"code\":\"" + code + "\",\"kind\":\"percent\",\"value\":10,\"startsAt\":\"" + now
                                + "\",\"endsAt\":\"" + now.plusDays(5) + "\"" + extra + "}"))
                .andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
    }

    @Test void rolesInsideACompanyAndPlatformCodesAreRespected() throws Exception {
        Company c = company(city());
        String viewer = "v-" + BookingApiTest.uid();
        String staff = "t-" + BookingApiTest.uid();
        for (String[] m : new String[][] {{viewer, "VIEWER"}, {staff, "STAFF"}}) {
            jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                    .param("s", m[0]).param("p", c.id()).param("r", m[1]).update();
        }
        assertThat(partner("/stats", viewer).get("money").isNull()).isTrue();
        mvc.perform(get(PARTNER + "/stats").with(BookingApiTest.as(staff, "business"))).andExpect(status().isForbidden());
        mvc.perform(get(PARTNER + "/promos").with(BookingApiTest.as(viewer, "business"))).andExpect(status().isForbidden());
        create(viewer, "VW" + BookingApiTest.uid().replace("-", "").toUpperCase(), "", 403);
        mvc.perform(get(PARTNER + "/stats").with(BookingApiTest.as("nobody-" + BookingApiTest.uid(), "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));

        // A platform-funded code aimed at this company is Control's: the company neither lists nor stops it.
        OffsetDateTime now = OffsetDateTime.now();
        String platform = body(mvc.perform(post("/api/v1/control/marketing/promos").with(BookingApiTest.control()).contentType(JSON)
                .content("{\"code\":\"PF" + BookingApiTest.uid().replace("-", "").toUpperCase() + "\",\"kind\":\"fixed\",\"value\":100,"
                        + "\"funding\":\"platform\",\"partnerId\":\"" + c.id() + "\",\"startsAt\":\"" + now + "\",\"endsAt\":\"" + now.plusDays(2) + "\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
        assertThat(partner("/promos", c.owner()).size()).isZero();
        mvc.perform(post(PARTNER + "/promos/" + platform + "/deactivate").with(BookingApiTest.as(c.owner(), "business")))
                .andExpect(status().isNotFound());
    }

    @Test void cancellingAnOrderRecordsOneBackendEventWithoutPersonalData() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(55);
        mvc.perform(post("/api/v1/partner/booking-requests/" + job.id() + "/cancel").with(BookingApiTest.as(job.business(), "business"))
                .contentType(JSON).content("{\"reason\":\"x\"}")).andExpect(status().isOk());
        String key = "booking-cancelled:" + job.id();
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_event WHERE name = 'booking_cancelled' AND dedupe_key = :k")
                .param("k", key).query(Long.class).single()).isEqualTo(1);
        String stored = jdbc.sql("SELECT props::text || subject_hash FROM mkt_event WHERE dedupe_key = :k").param("k", key)
                .query(String.class).single();
        assertThat(stored).contains("cancelled").doesNotContain(job.client()).doesNotContain("Абая");
    }

    @Autowired ApplicationEventPublisher publisher;

    @Test void aRepeatedPaymentSignalRecordsOneEvent() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(57);
        publisher.publishEvent(new OrderPaid(job.id()));
        publisher.publishEvent(new OrderPaid(job.id()));
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_event WHERE name = 'order_paid' AND dedupe_key = :k")
                .param("k", "order-paid:" + job.id()).query(Long.class).single()).isEqualTo(1);
    }

    @Test void freeTextAndPhonesNeverEnterEventProperties() throws Exception {
        String key = "q-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/me/marketing/events").with(BookingApiTest.as("u-" + key, "consumer")).contentType(JSON)
                .content("{\"name\":\"search_performed\",\"dedupeKey\":\"" + key + "\",\"props\":{\"category\":\"fix my sink\","
                        + "\"query\":\"sink\",\"results_count\":3}}")).andExpect(status().isAccepted());
        String stored = jdbc.sql("SELECT props::text FROM mkt_event WHERE dedupe_key LIKE :k || '|%'").param("k", key).query(String.class).single();
        assertThat(stored).isEqualTo("{\"results_count\": 3}");
    }
}
