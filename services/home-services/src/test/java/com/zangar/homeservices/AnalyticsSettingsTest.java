package com.zangar.homeservices;

import java.time.OffsetDateTime;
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
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Control analytics (095, 096) and settings (112, 115, 117). */
@SpringBootTest
@AutoConfigureMockMvc
class AnalyticsSettingsTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final String A = "/api/v1/control/analytics";
    private static final String S = "/api/v1/control/settings";
    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private RequestPostProcessor operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')").param("s", s).param("r", role).update();
        return OperatorRbacTest.operator(s);
    }

    private String seedOrders(String city, String partnerName, int n, String status) {
        UUID partner = UUID.randomUUID(), offer = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :n)").param("id", partner).param("n", partnerName).update();
        jdbc.sql("INSERT INTO service_offer(id, partner_id, city, title, summary, price_from, master_name, price_type) VALUES (:id, :p, :c, 'T', 'S', 1000, 'M', 'fixed')")
                .param("id", offer).param("p", partner).param("c", city).update();
        for (int i = 0; i < n; i++) {
            UUID id = UUID.randomUUID();
            jdbc.sql("""
                    INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, price_type, price_from)
                    VALUES (:id, :o, :p, :c, now() + (:d || ' days')::interval, 's', '1', :st, :k, 'fixed', 1000)""")
                    .param("id", id).param("o", offer).param("p", partner).param("c", "an-" + id).param("d", String.valueOf(i + 2)).param("st", status).param("k", "k-" + id).update();
        }
        return partner.toString();
    }

    /** Report request with real query parameters (a query string inside get(String) would be encoded twice). */
    private static org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder rq(String path, String... kv) {
        var b = get(A + path).param("from", OffsetDateTime.now().minusDays(2).toString()).param("to", OffsetDateTime.now().plusDays(1).toString());
        for (int i = 0; i < kv.length; i += 2) b = b.param(kv[i], kv[i + 1]);
        return b;
    }

    @Test void analyticsNeedsAnalyticsPermission() throws Exception {
        for (String path : new String[] {"/retention", "/reports/templates"}) {
            mvc.perform(get(A + path)).andExpect(status().isUnauthorized());
            mvc.perform(get(A + path).with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
            mvc.perform(get(A + path).with(operator("support"))).andExpect(status().isForbidden());
            mvc.perform(get(A + path).with(operator("analyst"))).andExpect(status().isOk());
        }
    }

    @Test void retentionHasFunnelCohortsAndValidatesPeriod() throws Exception {
        JsonNode r = body(mvc.perform(get(A + "/retention").with(operator("analyst"))).andExpect(status().isOk()).andReturn());
        assertThat(r.get("funnel").get("requests").asLong()).isGreaterThanOrEqualTo(0);
        assertThat(r.get("series").isArray()).isTrue();
        assertThat(r.get("cohorts").isArray()).isTrue();
        assertThat(r.get("definitions").size()).isPositive();
        for (JsonNode cohort : r.get("cohorts")) assertThat(cohort.get("monthBps").size()).isEqualTo(3);
        OffsetDateTime now = OffsetDateTime.now();
        mvc.perform(get(A + "/retention").param("from", now.toString()).param("to", now.minusDays(1).toString()).with(operator("analyst")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_period"));
    }

    @Test void reportPreviewAndCsvExport() throws Exception {
        String city = "rep-" + BookingApiTest.uid().replaceAll("[0-9]", "x");
        seedOrders(city, "=HYPERLINK(\"x\"),Ltd", 3, "pending");
        seedOrders(city, "Normal Co", 1, "cancelled");
        var analyst = operator("analyst");
        JsonNode p = body(mvc.perform(rq("/reports/preview", "type", "orders", "city", city).with(analyst)).andExpect(status().isOk()).andReturn());
        assertThat(p.get("metrics").get(0).get("key").asString()).isEqualTo("orders");
        assertThat(p.get("metrics").get(0).get("value").asLong()).isEqualTo(4);
        assertThat(p.get("metrics").get(3).get("value").asLong()).isEqualTo(1);
        JsonNode cancelledOnly = body(mvc.perform(rq("/reports/preview", "type", "orders", "city", city, "status", "cancelled").with(analyst)).andReturn());
        assertThat(cancelledOnly.get("metrics").get(0).get("value").asLong()).isEqualTo(1);
        JsonNode paid = body(mvc.perform(rq("/reports/preview", "type", "orders", "city", city, "paidOnly", "true").with(analyst)).andReturn());
        assertThat(paid.get("metrics").get(0).get("value").asLong()).isZero();

        MvcResult csv = mvc.perform(rq("/reports/export", "type", "orders", "city", city).with(analyst)).andExpect(status().isOk()).andReturn();
        String text = csv.getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        assertThat(text).startsWith("\uFEFForder_id,created_at,status,city,category,partner,paid_tenge,is_paid");
        assertThat(text).contains("\"'=HYPERLINK(\"\"x\"\"),Ltd\"");
        assertThat(text.lines().count()).isEqualTo(5);
        assertThat(csv.getResponse().getHeader("X-Report-Truncated")).isEqualTo("false");
        String biz = mvc.perform(rq("/reports/export", "type", "business", "city", city).with(analyst)).andReturn().getResponse().getContentAsString();
        assertThat(biz).contains("Normal Co");
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'analytics.report.export'").query(Long.class).single()).isPositive();
        mvc.perform(rq("/reports/export", "type", "orders", "format", "xlsx").with(analyst)).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("unsupported_format"));
        mvc.perform(rq("/reports/preview", "type", "nope").with(analyst)).andExpect(status().isUnprocessableEntity());
        mvc.perform(rq("/reports/preview", "type", "orders", "status", "hacked").with(analyst)).andExpect(status().isUnprocessableEntity());
        mvc.perform(rq("/reports/preview", "type", "finance").with(analyst)).andExpect(status().isOk());
    }

    @Test void reportTemplatesCrud() throws Exception {
        var analyst = operator("analyst");
        String name = "T-" + BookingApiTest.uid();
        String json = "{\"name\":\"" + name + "\",\"type\":\"orders\",\"params\":{\"group\":\"week\",\"statuses\":[\"completed\"],\"paidOnly\":true}}";
        JsonNode t = body(mvc.perform(post(A + "/reports/templates").with(analyst).contentType("application/json").content(json)).andExpect(status().isCreated()).andReturn());
        mvc.perform(post(A + "/reports/templates").with(analyst).contentType("application/json").content(json)).andExpect(status().isConflict());
        mvc.perform(post(A + "/reports/templates").with(analyst).contentType("application/json")
                .content("{\"name\":\"x" + name + "\",\"type\":\"orders\",\"params\":{\"statuses\":[\"bogus\"]}}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(delete(A + "/reports/templates/" + t.get("id").asString()).with(analyst)).andExpect(status().isNoContent());
        mvc.perform(delete(A + "/reports/templates/" + t.get("id").asString()).with(analyst)).andExpect(status().isNotFound());
    }

    @Test void notificationAndIntegrationSettingsAreHonest() throws Exception {
        JsonNode n = body(mvc.perform(get(S + "/notifications?app=client&limit=5").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(n.get("templateTotal").asInt()).isPositive();
        assertThat(n.get("templates").size()).isLessThanOrEqualTo(5);
        assertThat(n.get("templates").get(0).get("app").asString()).isEqualTo("client");
        assertThat(n.get("channels").get(1).get("status").asString()).isEqualTo("not_configured");
        assertThat(n.get("channels").get(1).get("noteCode").asString()).isEqualTo("sms_identity_only");
        mvc.perform(get(S + "/notifications?app=nope").with(BookingApiTest.control())).andExpect(status().isUnprocessableEntity());
        JsonNode i = body(mvc.perform(get(S + "/integrations").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(i.get("items").size()).isEqualTo(8);
        assertThat(i.toString()).doesNotContain("secret").doesNotContain("http");
        mvc.perform(get(S + "/integrations").with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
    }

    @Test void maintenanceModeBlocksProductApiButNotControlAndIsAudited() throws Exception {
        var admin = operator("super_admin");
        mvc.perform(put(S + "/maintenance/mode").with(operator("support")).contentType("application/json").content("{\"enabled\":true}")).andExpect(status().isForbidden());
        try {
            mvc.perform(put(S + "/maintenance/mode").with(admin).contentType("application/json").content("{\"enabled\":true,\"message\":\"Back soon\"}"))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.inForce").value(true));
            mvc.perform(get("/api/v1/booking-requests").with(BookingApiTest.as("m-" + BookingApiTest.uid(), "consumer")))
                    .andExpect(status().isServiceUnavailable()).andExpect(jsonPath("$.code").value("maintenance"))
                    .andExpect(jsonPath("$.message").value("Back soon"));
            mvc.perform(get(S + "/maintenance").with(BookingApiTest.control())).andExpect(status().isOk()).andExpect(jsonPath("$.journal[0].action").value("settings.maintenance.enable"));
        } finally {
            mvc.perform(put(S + "/maintenance/mode").with(admin).contentType("application/json").content("{\"enabled\":false}")).andExpect(status().isOk());
        }
        mvc.perform(get("/api/v1/booking-requests").with(BookingApiTest.as("m-" + BookingApiTest.uid(), "consumer"))).andExpect(status().isOk());
    }

    @Test void maintenanceWindowIsValidatedAndClearable() throws Exception {
        var admin = operator("super_admin");
        OffsetDateTime now = OffsetDateTime.now();
        String bad = "{\"startsAt\":\"" + now.plusHours(3) + "\",\"endsAt\":\"" + now.plusHours(2) + "\",\"reason\":\"planned_update\"}";
        mvc.perform(put(S + "/maintenance/window").with(admin).contentType("application/json").content(bad)).andExpect(status().isUnprocessableEntity());
        String ok = "{\"startsAt\":\"" + now.plusHours(2) + "\",\"endsAt\":\"" + now.plusHours(3) + "\",\"reason\":\"planned_update\"}";
        mvc.perform(put(S + "/maintenance/window").with(admin).contentType("application/json").content(ok)).andExpect(status().isOk())
                .andExpect(jsonPath("$.window.reason").value("planned_update")).andExpect(jsonPath("$.inForce").value(false));
        mvc.perform(delete(S + "/maintenance/window").with(admin)).andExpect(status().isOk()).andExpect(jsonPath("$.window").doesNotExist());
        mvc.perform(post(S + "/maintenance/integrity-check").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.checks.length()").value(4));
    }
}
