package com.zangar.homeservices;

import com.zangar.homeservices.marketing.application.ExperimentService;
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
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Experiments: validated variants, stable assignment, lifecycle, and no verdict while running or under the minimum sample. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock"})
class MarketingExperimentTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String CTL = "/api/v1/control/marketing/experiments";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private String newKey() { return "ab-" + UUID.randomUUID().toString().substring(0, 8); }

    private ResultHolder create(String key, String variants, int min, int expected) throws Exception {
        MvcResult r = mvc.perform(post(CTL).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"key\":\"" + key + "\",\"name\":\"Тест\",\"minSample\":" + min + ",\"variants\":" + variants + "}"))
                .andExpect(status().is(expected)).andReturn();
        return new ResultHolder(r.getResponse().getStatus() == 201 ? body(r) : null);
    }

    record ResultHolder(JsonNode json) {}

    private static final String TWO = "[{\"key\":\"control\",\"weightPercent\":50},{\"key\":\"b\",\"weightPercent\":50}]";

    private int callAssign(String subject, String key) throws Exception {
        return mvc.perform(post("/api/v1/me/marketing/experiments/" + key + "/assignment").with(BookingApiTest.as(subject, "consumer")))
                .andReturn().getResponse().getStatus();
    }

    @Test void variantsAreValidated() throws Exception {
        create(newKey(), "[{\"key\":\"control\",\"weightPercent\":50}]", 100, 422);
        create(newKey(), "[{\"key\":\"a\",\"weightPercent\":50},{\"key\":\"b\",\"weightPercent\":50}]", 100, 422); // first must be control
        create(newKey(), "[{\"key\":\"control\",\"weightPercent\":50},{\"key\":\"b\",\"weightPercent\":40}]", 100, 422); // sum != 100
        create(newKey(), "[{\"key\":\"control\",\"weightPercent\":50},{\"key\":\"control\",\"weightPercent\":50}]", 100, 422);
        create(newKey(), TWO, 5, 422); // min sample too low
        create("X", TWO, 100, 422);
        String k = newKey();
        create(k, TWO, 100, 201);
        create(k, TWO, 100, 409);
    }

    @Test void assignmentIsStableAndOnlyWhileRunning() throws Exception {
        String key = newKey();
        String id = create(key, TWO, 100, 201).json().get("id").asString();
        String s = "exp-" + BookingApiTest.uid();
        assertThat(callAssign(s, key)).isEqualTo(404); // draft: not visible
        mvc.perform(post(CTL + "/" + id + "/start").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(post(CTL + "/" + id + "/start").with(BookingApiTest.control())).andExpect(status().isConflict());
        String first = body(mvc.perform(post("/api/v1/me/marketing/experiments/" + key + "/assignment").with(BookingApiTest.as(s, "consumer")))
                .andExpect(status().isOk()).andReturn()).get("variant").asString();
        assertThat(first).isIn("control", "b");
        for (int i = 0; i < 3; i++) {
            assertThat(body(mvc.perform(post("/api/v1/me/marketing/experiments/" + key + "/assignment").with(BookingApiTest.as(s, "consumer")))
                    .andExpect(status().isOk()).andReturn()).get("variant").asString()).isEqualTo(first);
        }
        mvc.perform(post(CTL + "/" + id + "/stop").with(BookingApiTest.control())).andExpect(status().isOk());
        assertThat(callAssign(s, key)).isEqualTo(200); // existing assignment stays
        assertThat(callAssign("exp-new-" + BookingApiTest.uid(), key)).isEqualTo(404); // no new assignments after stop
        assertThat(callAssign(s, "no-such-key")).isEqualTo(404);
        // append-only
        try {
            jdbc.sql("UPDATE mkt_experiment_assignment SET variant = 'control' WHERE subject = :s").param("s", s).update();
            org.junit.jupiter.api.Assertions.fail("assignments must be append-only");
        } catch (DataAccessException expected) { /* ok */ }
    }

    @Test void deterministicBucketsFollowWeights() {
        UUID id = UUID.randomUUID();
        int control = 0;
        var variants = java.util.List.of(new ExperimentService.Variant("control", 30), new ExperimentService.Variant("b", 70));
        for (int i = 0; i < 2000; i++) {
            String v = ExperimentService.pick(variants, id, "subject-" + i);
            assertThat(v).isEqualTo(ExperimentService.pick(variants, id, "subject-" + i));
            if (v.equals("control")) control++;
        }
        assertThat(control).isBetween(500, 700); // ~30% of 2000
    }

    @Test void noVerdictWhileRunningOrUnderMinimumSample() throws Exception {
        String key = newKey();
        String id = create(key, TWO, 10, 201).json().get("id").asString();
        mvc.perform(post(CTL + "/" + id + "/start").with(BookingApiTest.control())).andExpect(status().isOk());
        UUID exp = UUID.fromString(id);
        for (int i = 0; i < 9; i++) insertAssignment(exp, "c-" + i + BookingApiTest.uid(), "control");
        for (int i = 0; i < 10; i++) insertAssignment(exp, "b-" + i + BookingApiTest.uid(), "b");
        JsonNode r = results(id);
        assertThat(r.get("sufficientSample").asBoolean()).isFalse();
        assertThat(r.get("decision").asString()).isEqualTo("insufficient_data");
        insertAssignment(exp, "c-extra" + BookingApiTest.uid(), "control");
        r = results(id);
        assertThat(r.get("sufficientSample").asBoolean()).isTrue();
        assertThat(r.get("decision").asString()).isEqualTo("keep_running"); // no peeking while running
        mvc.perform(post(CTL + "/" + id + "/stop").with(BookingApiTest.control())).andExpect(status().isOk());
        r = results(id);
        assertThat(r.get("decision").asString()).isEqualTo("no_significant_difference"); // nobody converted
        assertThat(r.get("variants").get(0).get("assigned").asLong()).isEqualTo(10L);
        mvc.perform(post(CTL + "/" + id + "/stop").with(BookingApiTest.control())).andExpect(status().isConflict());
    }

    @Test void rolesAreEnforced() throws Exception {
        mvc.perform(get(CTL).with(BookingApiTest.as("x-" + BookingApiTest.uid(), "consumer"))).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/me/marketing/experiments/abc/assignment").with(BookingApiTest.control())).andExpect(status().isForbidden());
    }

    private JsonNode results(String id) throws Exception {
        return body(mvc.perform(get(CTL + "/" + id + "/results").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
    }

    private void insertAssignment(UUID exp, String subject, String variant) {
        jdbc.sql("INSERT INTO mkt_experiment_assignment (experiment_id, subject, variant) VALUES (:e, :s, :v)").param("e", exp).param("s", subject).param("v", variant).update();
    }
}
