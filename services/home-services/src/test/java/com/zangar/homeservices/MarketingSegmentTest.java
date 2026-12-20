package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;

/** Consent is opt-in with append-only history; segments accept only the whitelisted rule language and expose counts above a minimum cohort. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingSegmentTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String ME = "/api/v1/me/marketing/consent";
    private static final String CTL = "/api/v1/control/marketing";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private JsonNode setConsent(String subject, String json) throws Exception {
        return body(mvc.perform(put(ME).with(BookingApiTest.as(subject, "consumer")).contentType("application/json").content(json))
                .andExpect(status().isOk()).andReturn());
    }

    @Test void consentIsOptInAndHistoryIsAppendOnly() throws Exception {
        String s = "consent-" + BookingApiTest.uid();
        JsonNode initial = body(mvc.perform(get(ME).with(BookingApiTest.as(s, "consumer"))).andExpect(status().isOk()).andReturn());
        assertThat(initial.get("push").asBoolean()).isFalse();
        assertThat(initial.get("maxPerWeek").asInt()).isEqualTo(3);
        assertThat(setConsent(s, "{\"push\":true}").get("push").asBoolean()).isTrue();
        setConsent(s, "{\"push\":true}"); // no change, no new history row
        JsonNode prefs = setConsent(s, "{\"quietStartMinute\":1380,\"quietEndMinute\":480,\"maxPerWeek\":1}");
        assertThat(prefs.get("push").asBoolean()).isTrue();
        assertThat(prefs.get("maxPerWeek").asInt()).isEqualTo(1);
        setConsent(s, "{\"push\":false}");
        assertThat(jdbc.sql("SELECT count(*) FROM mkt_consent_event WHERE channel = 'push' AND subject_hash IN (SELECT encode(sha256(convert_to('zangar-dev-salt:' || :s, 'UTF8')), 'hex'))")
                .param("s", s).query(Long.class).single()).isEqualTo(2L);
        assertThat(jdbc.sql("SELECT id FROM mkt_consent_event ORDER BY id DESC LIMIT 1").query(Long.class).single()).isPositive();
        try {
            jdbc.sql("DELETE FROM mkt_consent_event").update();
            org.junit.jupiter.api.Assertions.fail("history must be append-only");
        } catch (DataAccessException expected) {
            // append-only trigger
        }
        mvc.perform(put(ME).with(BookingApiTest.as(s, "consumer")).contentType("application/json").content("{}")).andExpect(status().isBadRequest());
        mvc.perform(put(ME).with(BookingApiTest.as(s, "consumer")).contentType("application/json").content("{\"maxPerWeek\":9}")).andExpect(status().isBadRequest());
        mvc.perform(get(ME).with(BookingApiTest.control())).andExpect(status().isForbidden());
    }

    @Test void segmentRulesAreWhitelistedAndCountsHideSmallCohorts() throws Exception {
        for (String bad : new String[] {
                "{\"rule\":{\"all\":[{\"field\":\"subject\",\"op\":\"eq\",\"value\":1}]}}",
                "{\"rule\":{\"all\":[{\"field\":\"orders_completed\",\"op\":\"like\",\"value\":1}]}}",
                "{\"rule\":{\"all\":[{\"field\":\"orders_completed\",\"op\":\"gte\",\"value\":\"1; DROP TABLE x\"}]}}",
                "{\"rule\":{\"all\":[{\"field\":\"city\",\"op\":\"in\",\"value\":[\"a' OR '1'='1\"]}]}}",
                "{\"rule\":{\"any\":[]}}"}) {
            mvc.perform(post(CTL + "/segments/preview").with(BookingApiTest.control()).contentType("application/json").content(bad))
                    .andExpect(status().isUnprocessableEntity());
        }
        String name = "Never ordered " + BookingApiTest.uid();
        JsonNode created = body(mvc.perform(post(CTL + "/segments").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"" + name + "\",\"rule\":{\"all\":[{\"field\":\"orders_completed\",\"op\":\"eq\",\"value\":0}]}}"))
                .andExpect(status().isCreated()).andReturn());
        String id = created.get("id").asString();
        // A rule matching nobody is below the minimum cohort: neither size nor reach is disclosed.
        JsonNode none = body(mvc.perform(post(CTL + "/segments/preview").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"rule\":{\"all\":[{\"field\":\"city\",\"op\":\"in\",\"value\":[\"no-such-city\"]}]}}")).andExpect(status().isOk()).andReturn());
        assertThat(none.get("belowThreshold").asBoolean()).isTrue();
        assertThat(none.get("size").isNull()).isTrue();
        // Enough users with zero completed orders to pass the threshold.
        for (int i = 0; i < 12; i++) {
            jdbc.sql("INSERT INTO user_profile (subject, display_name) VALUES (:s, 'Seg')").param("s", "seg-" + UUID.randomUUID()).update();
        }
        JsonNode est = body(mvc.perform(get(CTL + "/segments/" + id + "/estimate").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(est.get("belowThreshold").asBoolean()).isFalse();
        assertThat(est.get("size").asLong()).isGreaterThanOrEqualTo(12L);
        mvc.perform(post(CTL + "/segments/" + id + "/deactivate").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(get(CTL + "/segments/" + UUID.randomUUID() + "/estimate").with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(get(CTL + "/segments").with(BookingApiTest.as("x", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(CTL + "/consent/stats").with(BookingApiTest.control())).andExpect(status().isOk());
    }
}
