package com.zangar.homeservices;

import java.time.OffsetDateTime;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Control marketing read models: dashboard, promo/campaign pages and mailings (slots 081, 082, 085, 087). */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingCenterTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    private static final String BASE = "/api/v1/control/marketing";
    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    @org.junit.jupiter.api.BeforeEach void promosWithZangarMoney() {
        promoFlags(jdbc, true);
    }

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private JsonNode getJson(String path) throws Exception {
        return getJson(path, null);
    }

    private JsonNode getJson(String path, String q) throws Exception {
        var req = get(BASE + path).with(BookingApiTest.control());
        if (q != null) req = req.param("q", q);
        return body(mvc.perform(req).andExpect(status().isOk()).andReturn());
    }

    private String promo(String code, String kind, int value, int fromDays, int toDays) throws Exception {
        OffsetDateTime now = OffsetDateTime.now();
        String json = "{\"code\":\"" + code + "\",\"kind\":\"" + kind + "\",\"value\":" + value + ",\"startsAt\":\"" + now.plusDays(fromDays)
                + "\",\"endsAt\":\"" + now.plusDays(toDays) + "\"}";
        return body(mvc.perform(post(BASE + "/promos").with(BookingApiTest.control()).contentType("application/json").content(json))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private static String code(String prefix) { return prefix + BookingApiTest.uid().replace("-", "").toUpperCase(); }

    @Test void centerEndpointsAreControlOnly() throws Exception {
        for (String path : new String[] {"/dashboard", "/promos/page", "/campaigns/page", "/mailings"}) {
            mvc.perform(get(BASE + path)).andExpect(status().isUnauthorized());
            mvc.perform(get(BASE + path).with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
            mvc.perform(get(BASE + path).with(BookingApiTest.as("b", "business"))).andExpect(status().isForbidden());
        }
    }

    @Test void dashboardReturnsRealShapeAndRejectsBadPeriods() throws Exception {
        JsonNode d = getJson("/dashboard");
        assertThat(d.get("kpis").get("impressions").get("value").asLong()).isGreaterThanOrEqualTo(0);
        assertThat(d.get("series").isArray()).isTrue();
        assertThat(d.get("series").size()).isBetween(30, 33);
        assertThat(d.get("unavailable").size()).isPositive();
        OffsetDateTime now = OffsetDateTime.now();
        mvc.perform(get(BASE + "/dashboard").param("from", now.toString()).param("to", now.minusDays(1).toString()).with(BookingApiTest.control()))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_period"));
        mvc.perform(get(BASE + "/dashboard").param("from", now.minusDays(400).toString()).param("to", now.toString()).with(BookingApiTest.control()))
                .andExpect(status().isUnprocessableEntity());
    }

    @Test void promoPageFiltersCountsAndPaginates() throws Exception {
        String tag = code("PG");
        promo(tag + "A", "percent", 10, -1, 5);
        promo(tag + "B", "fixed", 500, 2, 9);
        String off = promo(tag + "C", "percent", 5, -1, 5);
        mvc.perform(post(BASE + "/promos/" + off + "/deactivate").with(BookingApiTest.control())).andExpect(status().isOk());

        JsonNode all = getJson("/promos/page?q=" + tag);
        assertThat(all.get("total").asLong()).isEqualTo(3);
        assertThat(all.get("items").size()).isEqualTo(3);
        assertThat(all.get("counts").get("active").asLong()).isGreaterThanOrEqualTo(1);
        assertThat(getJson("/promos/page?q=" + tag + "&status=scheduled").get("total").asLong()).isEqualTo(1);
        assertThat(getJson("/promos/page?q=" + tag + "&status=disabled").get("items").get(0).get("code").asString()).isEqualTo(tag + "C");
        assertThat(getJson("/promos/page?q=" + tag + "&kind=fixed").get("total").asLong()).isEqualTo(1);
        JsonNode first = getJson("/promos/page?q=" + tag + "&limit=2&offset=0");
        JsonNode second = getJson("/promos/page?q=" + tag + "&limit=2&offset=2");
        assertThat(first.get("items").size()).isEqualTo(2);
        assertThat(second.get("items").size()).isEqualTo(1);
        assertThat(first.get("total").asLong()).isEqualTo(3);
    }

    @Test void searchTermsAreLiteralAndInputIsValidated() throws Exception {
        assertThat(getJson("/promos/page", "%").get("total").asLong()).isZero();
        mvc.perform(get(BASE + "/promos/page").param("status", "nope").with(BookingApiTest.control())).andExpect(status().isUnprocessableEntity());
        mvc.perform(get(BASE + "/campaigns/page").param("channel", "nope").with(BookingApiTest.control())).andExpect(status().isUnprocessableEntity());
        mvc.perform(get(BASE + "/mailings").param("channel", "google_ads").with(BookingApiTest.control())).andExpect(status().isUnprocessableEntity());
        assertThat(getJson("/promos/page?limit=100000").get("limit").asInt()).isEqualTo(100);
        assertThat(getJson("/promos/page?offset=-5").get("offset").asInt()).isZero();
    }

    @Test void campaignsAndMailingsPages() throws Exception {
        String name = "Центр " + BookingApiTest.uid();
        String json = "{\"name\":\"" + name + "\",\"objective\":\"retention\",\"channel\":\"push\",\"cities\":[\"almaty\"],"
                + "\"startsAt\":\"" + OffsetDateTime.now().plusHours(1) + "\",\"endsAt\":\"" + OffsetDateTime.now().plusDays(3) + "\","
                + "\"budgetTotalTenge\":50000,\"budgetDailyTenge\":5000}";
        mvc.perform(post(BASE + "/campaigns").with(BookingApiTest.control()).contentType("application/json").content(json)).andExpect(status().isCreated());
        JsonNode c = getJson("/campaigns/page?channel=push", name);
        assertThat(c.get("page").get("total").asLong()).isEqualTo(1);
        assertThat(c.get("page").get("items").get(0).get("budgetTotalTenge").asLong()).isEqualTo(50000);
        assertThat(c.get("page").get("counts").get("DRAFT").asLong()).isGreaterThanOrEqualTo(1);
        assertThat(c.get("totals").get("budgetTotalTenge").asLong()).isGreaterThanOrEqualTo(50000);
        JsonNode m = getJson("/mailings?channel=push", name);
        assertThat(m.get("page").get("total").asLong()).isEqualTo(1);
        assertThat(m.get("page").get("items").get(0).get("deliverable").asBoolean()).isTrue();
        assertThat(m.get("page").get("items").get(0).get("sent").asLong()).isZero();
        assertThat(m.get("unavailable").size()).isPositive();
    }
}
