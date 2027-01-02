package com.zangar.homeservices;

import java.time.OffsetDateTime;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Control analytics overview (088-090, 094) and order settings (110). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlOverviewPolicyApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final String OVERVIEW = "/api/v1/control/analytics/overview";
    private static final String POLICY = "/api/v1/control/settings/orders";
    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private RequestPostProcessor operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')").param("s", s).param("r", role).update();
        return OperatorRbacTest.operator(s);
    }

    private UUID offer(String city) {
        UUID partner = UUID.randomUUID(), offer = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, 'Overview Co')").param("id", partner).update();
        jdbc.sql("INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, price_type) VALUES (:id, :p, :c, 'T', 'S', 1000, 'M', 'fixed')")
                .param("id", offer).param("p", partner).param("c", city).update();
        return offer;
    }

    private void order(UUID offer, String customer, String status, int daysAgo, int slot) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, price_type, price_from, created_at)
                SELECT :id, id, partner_id, :c, now() + (:s || ' days')::interval, 's', '1', :st, :k, 'fixed', 1000, now() - (:d || ' days')::interval
                FROM service_offer WHERE id = :o""")
                .param("id", id).param("o", offer).param("c", customer).param("s", String.valueOf(slot)).param("st", status)
                .param("k", "k-" + id).param("d", String.valueOf(daysAgo)).update();
    }

    private JsonNode overview(String city) throws Exception {
        return body(mvc.perform(get(OVERVIEW).param("from", OffsetDateTime.now().minusDays(7).toString())
                        .param("to", OffsetDateTime.now().plusMinutes(1).toString()).param("city", city).with(operator("analyst")))
                .andExpect(status().isOk()).andReturn());
    }

    @Test void overviewNeedsAnalyticsPermissionAndAValidPeriod() throws Exception {
        String now = OffsetDateTime.now().toString();
        String earlier = OffsetDateTime.now().minusDays(1).toString();
        mvc.perform(get(OVERVIEW).param("from", earlier).param("to", now)).andExpect(status().isUnauthorized());
        mvc.perform(get(OVERVIEW).param("from", earlier).param("to", now).with(operator("support"))).andExpect(status().isForbidden());
        mvc.perform(get(OVERVIEW).param("from", now).param("to", earlier).with(operator("analyst")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_period"));
    }

    @Test void overviewAggregatesThePeriodAndThePreviousOneWithoutIdentities() throws Exception {
        String city = "ov-" + BookingApiTest.uid().replaceAll("[0-9]", "x");
        UUID offer = offer(city);
        String repeat = "cust-" + UUID.randomUUID(), fresh = "cust-" + UUID.randomUUID();
        order(offer, repeat, "completed", 10, 1);   // previous period
        order(offer, repeat, "pending", 2, 2);
        order(offer, fresh, "completed", 1, 3);
        order(offer, "cust-" + UUID.randomUUID(), "cancelled", 1, 4);

        JsonNode o = overview(city);
        assertThat(o.get("totals").get("orders").asLong()).isEqualTo(3);
        assertThat(o.get("totals").get("completed").asLong()).isEqualTo(1);
        assertThat(o.get("totals").get("cancelled").asLong()).isEqualTo(1);
        assertThat(o.get("previous").get("orders").asLong()).isEqualTo(1);
        JsonNode c = o.get("customers");
        assertThat(c.get("total").asLong()).isEqualTo(2);
        assertThat(c.get("active").asLong()).isEqualTo(2);
        assertThat(c.get("added").asLong()).isEqualTo(1);
        assertThat(c.get("oneOrder").asLong()).isEqualTo(1);
        assertThat(c.get("twoOrders").asLong()).isEqualTo(1);
        assertThat(c.get("avgOrdersHundredths").asLong()).isEqualTo(150);
        assertThat(c.get("avgIntervalDaysTenths").asLong()).isBetween(79L, 81L);
        assertThat(o.get("days").size()).isBetween(8, 9);
        assertThat(o.get("days").get(o.get("days").size() - 1).get("totalCustomers").asLong()).isEqualTo(2);
        assertThat(o.get("cities").get(0).get("orders").asLong()).isEqualTo(3);
        assertThat(o.toString()).doesNotContain(repeat).doesNotContain(fresh);
    }

    @Test void overviewOfAnEmptyScopeHasNoAverages() throws Exception {
        JsonNode o = overview("nowhere-city");
        assertThat(o.get("totals").get("orders").asLong()).isZero();
        assertThat(o.get("customers").get("avgOrdersHundredths").isNull()).isTrue();
        assertThat(o.get("customers").get("avgIntervalDaysTenths").isNull()).isTrue();
    }

    @Test void orderSettingsAreReadByControlAndChangedBySuperAdminsOnlyWithTheCurrentVersion() throws Exception {
        mvc.perform(get(POLICY)).andExpect(status().isUnauthorized());
        mvc.perform(get(POLICY).with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
        JsonNode before = body(mvc.perform(get(POLICY).with(operator("support"))).andExpect(status().isOk()).andReturn());
        int version = before.get("version").asInt();
        String valid = "{\"decisionWindowMinutes\":45,\"minLeadMinutes\":0,\"version\":" + version + "}";
        mvc.perform(put(POLICY).with(operator("support")).contentType(MediaType.APPLICATION_JSON).content(valid)).andExpect(status().isForbidden());
        RequestPostProcessor admin = operator("super_admin");
        mvc.perform(put(POLICY).with(admin).contentType(MediaType.APPLICATION_JSON)
                .content("{\"decisionWindowMinutes\":5,\"minLeadMinutes\":0,\"version\":" + version + "}")).andExpect(status().isBadRequest());
        try {
            mvc.perform(put(POLICY).with(admin).contentType(MediaType.APPLICATION_JSON).content(valid)).andExpect(status().isOk())
                    .andExpect(jsonPath("$.decisionWindowMinutes").value(45)).andExpect(jsonPath("$.version").value(version + 1))
                    .andExpect(jsonPath("$.journal[0].actor").exists());
            mvc.perform(put(POLICY).with(admin).contentType(MediaType.APPLICATION_JSON).content(valid))
                    .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("stale_version"));
            assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'settings.orders.update'").query(Long.class).single()).isPositive();
        } finally {
            jdbc.sql("UPDATE control_order_policy SET decision_window_minutes = 30, min_lead_minutes = 0").update();
        }
    }

    @Test void orderSettingsAreEnforcedOnCustomerSlotsAndNewRequests() throws Exception {
        String business = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType(MediaType.APPLICATION_JSON)
                .content("{\"name\":\"Policy " + business + "\",\"memberSubject\":\"" + business + "\"}")).andExpect(status().isCreated());
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(business, "business")).contentType(MediaType.APPLICATION_JSON)
                .content("{\"name\":\"Master\"}")).andExpect(status().isCreated());
        MvcResult created = mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(business, "business"))
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"city":"almaty","title":"Policy","summary":"S","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"M","included":["a"],
                                 "workStart":"09:00","workEnd":"13:00","slotMinutes":60,"rating":4.8,"reviews":1}"""))
                .andExpect(status().isCreated()).andReturn();
        String service = body(created).get("id").asString();
        String tomorrow = java.time.LocalDate.now(java.time.ZoneId.of("Asia/Almaty")).plusDays(1).toString();
        String slot = BookingApiTest.slot(1, 9);
        try {
            jdbc.sql("UPDATE control_order_policy SET min_lead_minutes = 2880, decision_window_minutes = 90").update();
            JsonNode slots = body(mvc.perform(get("/api/v1/services/" + service + "/slots").param("date", tomorrow)
                    .with(BookingApiTest.as("lead", "consumer"))).andExpect(status().isOk()).andReturn());
            assertThat(slots.get(0).get("available").asBoolean()).isFalse();
            mvc.perform(book(service, slot)).andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_slot"));

            jdbc.sql("UPDATE control_order_policy SET min_lead_minutes = 0").update();
            JsonNode booked = body(mvc.perform(book(service, slot)).andExpect(status().isCreated()).andReturn());
            OffsetDateTime deadline = OffsetDateTime.parse(booked.get("decisionDeadline").asString());
            assertThat(java.time.Duration.between(OffsetDateTime.now(), deadline).toMinutes()).isBetween(88L, 90L);
        } finally {
            jdbc.sql("UPDATE control_order_policy SET decision_window_minutes = 30, min_lead_minutes = 0").update();
        }
    }

    private org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder book(String service, String slot) {
        return post("/api/v1/booking-requests").with(BookingApiTest.as("lead-" + BookingApiTest.uid(), "consumer"))
                .header("Idempotency-Key", "key-" + BookingApiTest.uid()).contentType(MediaType.APPLICATION_JSON)
                .content("{\"serviceId\":\"" + service + "\",\"slot\":\"" + slot + "\",\"street\":\"s\",\"apartment\":\"1\"}");
    }
}
