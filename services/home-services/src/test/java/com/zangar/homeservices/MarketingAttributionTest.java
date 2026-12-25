package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.OffsetDateTime;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;

/** Touches are validated, deduplicated and append-only; first/last-touch models are computed over succeeded payments. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.marketing.attribution-min-group=1"})
class MarketingAttributionTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String ME = "/api/v1/me/marketing/attribution";
    private static final String CTL = "/api/v1/control/marketing/attribution/summary";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private void touch(String subject, String json, int expected) throws Exception {
        mvc.perform(post(ME).with(BookingApiTest.as(subject, "consumer")).contentType("application/json").content(json)).andExpect(status().is(expected));
    }

    private JsonNode summary(String model) throws Exception {
        OffsetDateTime from = OffsetDateTime.now().minusDays(1);
        OffsetDateTime to = OffsetDateTime.now().plusDays(1);
        return body(mvc.perform(get(CTL).param("model", model).param("from", from.toString()).param("to", to.toString()).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andReturn());
    }

    private JobFlow.Job paidOrder(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/start").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Работа\",\"amountTenge\":9000}")).andExpect(status().isCreated());
        JsonNode est = body(mvc.perform(get("/api/v1/me/orders/" + j.id() + "/documents/estimate").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andReturn());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + est.get("lines").get(0).get("id").asString() + "/approve")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        return j;
    }

    @Test void touchesAreValidatedDeduplicatedAndAppendOnly() throws Exception {
        String s = "attr-" + BookingApiTest.uid();
        touch(s, "{\"source\":\"instagram\",\"medium\":\"social\"}", 204);
        touch(s, "{\"source\":\"instagram\",\"medium\":\"social\"}", 204); // duplicate within the hour: ignored
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_attribution_touch WHERE subject = :s").param("s", s).query(Long.class).single()).isEqualTo(1L);
        touch(s, "{\"source\":\"Bad Source!\"}", 422);
        touch(s, "{\"source\":\"x\",\"campaign\":\"" + UUID.randomUUID() + "\"}", 422);
        mvc.perform(post(ME).with(BookingApiTest.control()).contentType("application/json").content("{\"source\":\"x\"}")).andExpect(status().isForbidden());
        try {
            jdbc.sql("UPDATE mkt_attribution_touch SET source = 'y' WHERE subject = :s").param("s", s).update();
            org.junit.jupiter.api.Assertions.fail("touches must be append-only");
        } catch (DataAccessException expected) {
            // append-only trigger
        }
        mvc.perform(get(CTL).param("model", "bogus").param("from", OffsetDateTime.now().minusDays(1).toString()).param("to", OffsetDateTime.now().toString())
                .with(BookingApiTest.control())).andExpect(status().isBadRequest());
    }

    @Test void firstAndLastTouchDifferForTheSameCustomer() throws Exception {
        JobFlow.Job j = paidOrder(37);
        // Touches predate the payment: first = tiktok_first, last = telegram_last.
        jdbc.sql("INSERT INTO mkt_attribution_touch (subject, source, medium, touched_at) VALUES (:s, 'tiktok_first', 'ads', now() - interval '2 hours')").param("s", j.client()).update();
        jdbc.sql("INSERT INTO mkt_attribution_touch (subject, source, medium, touched_at) VALUES (:s, 'telegram_last', 'post', now() - interval '1 hour')").param("s", j.client()).update();
        JsonNode intent = body(mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents").with(BookingApiTest.as(j.client(), "consumer"))
                .header("Idempotency-Key", "attr-1")).andExpect(status().isCreated()).andReturn());
        mvc.perform(post("/api/v1/me/payments/" + intent.get("id").asString() + "/confirm").with(BookingApiTest.as(j.client(), "consumer"))
                .contentType("application/json").content("{}")).andExpect(status().isOk());
        assertThat(sources(summary("first_touch"))).contains("tiktok_first").doesNotContain("telegram_last");
        assertThat(sources(summary("last_touch"))).contains("telegram_last").doesNotContain("tiktok_first");
        JsonNode last = summary("last_touch");
        assertThat(last.get("totalOrders").asLong()).isGreaterThanOrEqualTo(1L);
        assertThat(last.get("note").asString()).contains("no CAC");
    }

    private static java.util.List<String> sources(JsonNode summary) {
        java.util.List<String> out = new java.util.ArrayList<>();
        summary.get("rows").forEach(r -> out.add(r.get("source").asString()));
        return out;
    }
}
