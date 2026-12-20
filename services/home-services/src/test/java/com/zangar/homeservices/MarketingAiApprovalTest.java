package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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
import tools.jackson.databind.JsonNode;

/** Approval Center: policy at request/approve/execute time, derived kind and spend, single execution, immutability, expiry, audit. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingAiApprovalTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String AI = "/api/v1/control/marketing/ai";
    private static final String MKT = "/api/v1/control/marketing";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private void flag(String key, boolean on) throws Exception {
        mvc.perform(put(MKT + "/flags/" + key).with(BookingApiTest.control()).contentType("application/json").content("{\"enabled\":" + on + "}"))
                .andExpect(status().isOk());
    }

    private void settings(int level, boolean stop, boolean ext, long daily, long total) throws Exception {
        mvc.perform(put(AI + "/settings").with(BookingApiTest.control()).contentType("application/json").content(
                "{\"autonomyLevel\":" + level + ",\"emergencyStop\":" + stop + ",\"externalOpsEnabled\":" + ext + ",\"autopilotEnabled\":false,"
                        + "\"monthlyLimitMicroUsd\":0,\"maxDailySpendTenge\":" + daily + ",\"maxTotalSpendTenge\":" + total + "}"))
                .andExpect(status().isOk());
    }

    private void reset() throws Exception {
        settings(2, false, false, 0, 0);
        flag("marketing.ai", false);
        flag("marketing.ads_paid", false);
    }

    /** A campaign that is approved and SCHEDULED, i.e. ready for the launch action. */
    private UUID scheduled(String channel, long budget) throws Exception {
        OffsetDateTime now = OffsetDateTime.now();
        String json = "{\"name\":\"AI approval test\",\"objective\":\"acquisition\",\"channel\":\"" + channel + "\",\"budgetTotalTenge\":" + budget
                + ",\"budgetDailyTenge\":" + (budget == 0 ? 0 : budget / 2) + ",\"startsAt\":\"" + now.plusMinutes(5) + "\",\"endsAt\":\"" + now.plusDays(2) + "\"}";
        JsonNode c = body(mvc.perform(post(MKT + "/campaigns").with(BookingApiTest.control()).contentType("application/json").content(json))
                .andExpect(status().isCreated()).andReturn());
        UUID id = UUID.fromString(c.get("id").asText());
        mvc.perform(post(MKT + "/campaigns/" + id + "/submit").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(post(MKT + "/campaigns/" + id + "/approve").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(post(MKT + "/campaigns/" + id + "/actions/schedule").with(BookingApiTest.control())).andExpect(status().isOk());
        return id;
    }

    private JsonNode request(UUID campaign, String key, int expected) throws Exception {
        String k = key == null ? "" : ",\"idempotencyKey\":\"" + key + "\"";
        return body(mvc.perform(post(AI + "/approvals").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"campaignId\":\"" + campaign + "\",\"rationale\":\"test\"" + k + "}")).andExpect(status().is(expected)).andReturn());
    }

    private void decide(String id, String decision, int expected) throws Exception {
        mvc.perform(post(AI + "/approvals/" + id + "/decision").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"decision\":\"" + decision + "\"}")).andExpect(status().is(expected));
    }

    @Test
    void onlyControlAndOffByDefault() throws Exception {
        mvc.perform(get(AI + "/approvals").with(BookingApiTest.as("x", "business"))).andExpect(status().isForbidden());
        mvc.perform(get(AI + "/approvals")).andExpect(status().isUnauthorized());
        UUID c = scheduled("in_app_banner", 0);
        mvc.perform(post(AI + "/approvals").with(BookingApiTest.control()).contentType("application/json").content("{\"campaignId\":\"" + c + "\"}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("feature_disabled"));
    }

    @Test
    void internalLaunchNeedsLevelThreeThenApprovalThenRunsExactlyOnce() throws Exception {
        flag("marketing.ai", true);
        try {
            UUID c = scheduled("in_app_banner", 0);
            request(c, null, 409); // level 2 default: no approvals at all
            settings(3, false, false, 0, 0);
            JsonNode a = request(c, "idem-key-0001", 201);
            assertThat(a.get("status").asText()).isEqualTo("PENDING_APPROVAL");
            assertThat(a.get("kind").asText()).isEqualTo("INTERNAL_CHANGE");
            assertThat(request(c, "idem-key-0001", 201).get("id").asText()).isEqualTo(a.get("id").asText());
            String id = a.get("id").asText();
            mvc.perform(post(AI + "/approvals/" + id + "/execute").with(BookingApiTest.control())).andExpect(status().isConflict()); // not approved yet
            decide(id, "approve", 200);
            decide(id, "approve", 409);
            mvc.perform(post(AI + "/approvals/" + id + "/execute").with(BookingApiTest.control())).andExpect(status().isOk())
                    .andExpect(jsonPath("$.status").value("EXECUTED"));
            mvc.perform(post(AI + "/approvals/" + id + "/execute").with(BookingApiTest.control())).andExpect(status().isConflict());
            mvc.perform(get(MKT + "/campaigns/" + c).with(BookingApiTest.control())).andExpect(jsonPath("$.status").value("ACTIVE"));
            assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'marketing.ai.approval.execute' AND resource_id LIKE :r")
                    .param("r", id + "%").query(Long.class).single()).isEqualTo(1L);
        } finally {
            reset();
        }
    }

    @Test
    void paidLaunchIsDerivedFromTheCampaignAndBoundByFlagsAndLimits() throws Exception {
        flag("marketing.ai", true);
        try {
            UUID c = scheduled("google_ads", 100_000);
            settings(3, false, true, 0, 0);
            request(c, null, 404); // marketing.ads_paid is off
            flag("marketing.ads_paid", true);
            settings(3, false, false, 200_000, 200_000);
            request(c, null, 409); // external operations disabled
            settings(3, false, true, 50_000, 50_000);
            request(c, null, 409); // budget above the owner's ceiling
            settings(3, false, true, 200_000, 200_000);
            JsonNode a = request(c, null, 201);
            assertThat(a.get("kind").asText()).isEqualTo("EXTERNAL_SPEND");
            assertThat(a.get("spendTenge").asLong()).isEqualTo(100_000L); // taken from the campaign, not from the request
            settings(3, true, true, 200_000, 200_000); // emergency stop
            decide(a.get("id").asText(), "approve", 409);
            settings(3, false, true, 200_000, 200_000);
            decide(a.get("id").asText(), "reject", 200);
            decide(a.get("id").asText(), "approve", 409); // terminal
        } finally {
            reset();
        }
    }

    @Test
    void emergencyStopBlocksExecutionOfAnAlreadyApprovedRequest() throws Exception {
        flag("marketing.ai", true);
        try {
            UUID c = scheduled("in_app_banner", 0);
            settings(3, false, false, 0, 0);
            String id = request(c, null, 201).get("id").asText();
            decide(id, "approve", 200);
            settings(3, true, false, 0, 0);
            mvc.perform(post(AI + "/approvals/" + id + "/execute").with(BookingApiTest.control())).andExpect(status().isConflict())
                    .andExpect(jsonPath("$.code").value("emergency_stop"));
            mvc.perform(get(MKT + "/campaigns/" + c).with(BookingApiTest.control())).andExpect(jsonPath("$.status").value("SCHEDULED"));
            settings(3, false, false, 0, 0);
            decide(id, "cancel", 200);
        } finally {
            reset();
        }
    }

    @Test
    void parametersAreImmutableStatusGraphIsGuardedAndExpiredRequestsCannotRun() throws Exception {
        flag("marketing.ai", true);
        try {
            UUID c = scheduled("in_app_banner", 0);
            settings(3, false, false, 0, 0);
            String id = request(c, null, 201).get("id").asText();
            assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_ai_approval SET spend_tenge = 999 WHERE id = CAST(:id AS uuid)").param("id", id).update())
                    .hasMessageContaining("immutable");
            assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_ai_approval SET params = CAST('{\"campaignId\":\"" + UUID.randomUUID() + "\"}' AS jsonb) WHERE id = CAST(:id AS uuid)")
                    .param("id", id).update()).hasMessageContaining("immutable");
            assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_ai_approval SET status = 'EXECUTED' WHERE id = CAST(:id AS uuid)").param("id", id).update())
                    .hasMessageContaining("invalid approval transition");
            assertThatThrownBy(() -> jdbc.sql("DELETE FROM mkt_ai_approval WHERE id = CAST(:id AS uuid)").param("id", id).update())
                    .hasMessageContaining("never deleted");
            // expiry is applied when the request is read: an expired request cannot be approved
            jdbc.sql("ALTER TABLE mkt_ai_approval DISABLE TRIGGER mkt_ai_approval_guard").update();
            jdbc.sql("UPDATE mkt_ai_approval SET expires_at = now() - interval '1 minute' WHERE id = CAST(:id AS uuid)").param("id", id).update();
            jdbc.sql("ALTER TABLE mkt_ai_approval ENABLE TRIGGER mkt_ai_approval_guard").update();
            decide(id, "approve", 409);
            mvc.perform(get(AI + "/approvals/" + id).with(BookingApiTest.control())).andExpect(jsonPath("$.status").value("EXPIRED"));
        } finally {
            reset();
        }
    }
}
