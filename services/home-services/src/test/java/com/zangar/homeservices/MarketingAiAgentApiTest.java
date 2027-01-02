package com.zangar.homeservices;

import com.zangar.homeservices.marketing.ai.application.AiApprovalService;
import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Marketing agent registry: Control-only, draft-only mock tasks, recorded usage, policy stops and no agent in the Approval Center. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingAiAgentApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired AiApprovalService approvals;

    private static final String BASE = "/api/v1/control/marketing/ai";

    private void flag(boolean on) throws Exception {
        mvc.perform(put("/api/v1/control/marketing/flags/marketing.ai").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"enabled\":" + on + "}")).andExpect(status().isOk());
    }

    private ResultActions submit(String agent, String action, String brief) throws Exception {
        return mvc.perform(post(BASE + "/agents/" + agent + "/tasks").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"action\":\"" + action + "\",\"brief\":\"" + brief + "\"}"));
    }

    private void settings(int level, boolean stop) throws Exception {
        mvc.perform(put(BASE + "/settings").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"autonomyLevel\":" + level + ",\"emergencyStop\":" + stop + ",\"externalOpsEnabled\":false,"
                        + "\"autopilotEnabled\":false,\"monthlyLimitMicroUsd\":0,\"maxDailySpendTenge\":0,\"maxTotalSpendTenge\":0}"))
                .andExpect(status().isOk());
    }

    @Test
    void theRegistryIsControlOnly() throws Exception {
        for (String role : new String[] {"consumer", "business", "pro"}) {
            mvc.perform(get(BASE + "/agents").with(BookingApiTest.as("x", role))).andExpect(status().isForbidden());
            mvc.perform(post(BASE + "/agents/research/tasks").with(BookingApiTest.as("x", role)).contentType("application/json")
                    .content("{\"action\":\"research_brief\",\"brief\":\"x\"}")).andExpect(status().isForbidden());
        }
        mvc.perform(get(BASE + "/agents")).andExpect(status().isUnauthorized());
        mvc.perform(get(BASE + "/agents").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(AgentCatalog.agents().size()))
                .andExpect(jsonPath("$[0].id").value("director")).andExpect(jsonPath("$[0].actions[1].requiresApproval").value(true));
    }

    @Test
    void aTaskReturnsAReadableMockDraftAndRecordsARedactedRunAndUsage() throws Exception {
        submit("designer", "design_brief", "Banner").andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("feature_disabled"));
        flag(true);
        try {
            String created = submit("designer", "design_brief", "Banner, call +7 701 123 45 67").andExpect(status().isCreated())
                    .andExpect(jsonPath("$.status").value("SUCCEEDED")).andExpect(jsonPath("$.mock").value(true))
                    .andExpect(jsonPath("$.draft").value(true)).andExpect(jsonPath("$.requiresHumanApproval").value(true))
                    .andReturn().getResponse().getContentAsString();
            JsonNode task = BookingApiTest.JSON.readTree(created);
            String id = task.get("id").asText();
            assertThat(task.get("output").asText()).startsWith("[MOCK]");
            mvc.perform(get(BASE + "/agent-tasks/" + id).with(BookingApiTest.control())).andExpect(status().isOk())
                    .andExpect(jsonPath("$.output").value(task.get("output").asText()));
            assertThat(jdbc.sql("SELECT brief_redacted FROM mkt_ai_run WHERE id = CAST(:id AS uuid) AND purpose = 'design_brief' AND mock")
                    .param("id", id).query(String.class).single()).doesNotContain("701 123");
            assertThat(jdbc.sql("SELECT count(*) FROM mkt_ai_usage WHERE run_id = CAST(:id AS uuid) AND cost_micro_usd = 0").param("id", id)
                    .query(Long.class).single()).isEqualTo(1L);
            assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'marketing.ai.agent_task'")
                    .query(Long.class).single()).isGreaterThanOrEqualTo(1L);
            mvc.perform(get(BASE + "/agent-tasks/" + UUID.randomUUID()).with(BookingApiTest.control())).andExpect(status().isNotFound());
        } finally {
            flag(false);
        }
    }

    @Test
    void forbiddenAndForeignActionsAreRefusedAndTheStopAndAutonomyApply() throws Exception {
        flag(true);
        try {
            for (String forbidden : AgentCatalog.FORBIDDEN_ACTIONS) {
                submit("director", forbidden, "do it").andExpect(status().isForbidden())
                        .andExpect(jsonPath("$.code").value("agent_action_forbidden"));
            }
            submit("analyst", "copy_draft", "x").andExpect(status().isUnprocessableContent())
                    .andExpect(jsonPath("$.code").value("agent_action_not_allowed"));
            submit("nobody", "copy_draft", "x").andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("agent_not_found"));
            settings(1, false);
            submit("copywriter", "copy_draft", "x").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("level_below_draft"));
            submit("analyst", "metrics_summary", "x").andExpect(status().isCreated());
            settings(0, false);
            submit("analyst", "metrics_summary", "x").andExpect(status().isConflict());
            settings(2, true);
            submit("analyst", "metrics_summary", "x").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("emergency_stop"));
        } finally {
            settings(2, false);
            flag(false);
        }
    }

    @Test
    void anAgentPrincipalCannotRequestDecideOrExecuteAnApproval() {
        UUID id = UUID.randomUUID();
        for (AgentCatalog.Agent agent : AgentCatalog.agents()) {
            refused(() -> approvals.request(agent.principal(), id, "mine", null));
            refused(() -> approvals.decide(agent.principal(), id, "approve", null));
            refused(() -> approvals.execute(agent.principal(), id));
        }
    }

    private static void refused(org.assertj.core.api.ThrowableAssert.ThrowingCallable call) {
        assertThatThrownBy(call).isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.code()).isEqualTo("agent_not_permitted"));
    }
}
