package com.zangar.homeservices;

import com.zangar.homeservices.marketing.ai.domain.AgentCatalog;
import io.micrometer.core.instrument.MeterRegistry;
import java.time.LocalDate;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Content library and stored agent drafts: review by another person, no agent approval, history, pages and counters. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingContentApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired MeterRegistry meters;

    private static final String BASE = "/api/v1/control/marketing";
    private static final String AUTHOR = "content-author";
    private static final String APPROVER = "content-approver";

    @BeforeEach
    void operators() {
        operator(AUTHOR, "marketing_admin");
        operator(APPROVER, "marketing_admin");
        operator("content-manager", "marketing_manager");
        operator("content-reader", "marketing_analyst");
        operator("agent:copywriter", "marketing_admin");
    }

    private void operator(String subject, String role) {
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'T', :r, 'test') ON CONFLICT DO NOTHING")
                .param("s", subject).param("r", role).update();
    }

    private static RequestPostProcessor op(String subject) {
        return jwt().jwt(j -> j.subject(subject).audience(java.util.List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private ResultActions send(MockHttpServletRequestBuilder request, String subject, String json) throws Exception {
        return mvc.perform(request.with(op(subject)).contentType("application/json").content(json));
    }

    private static JsonNode body(ResultActions result) throws Exception {
        return BookingApiTest.JSON.readTree(result.andReturn().getResponse().getContentAsString());
    }

    private static String item(String extra, String text) {
        String variant = "{\"title\":\"Title\",\"body\":\"" + text + "\"}";
        return "{\"type\":\"social_post\",\"name\":\"Autumn post\"," + extra + "\"cities\":[\"almaty\"],\"variants\":{\"ru\":" + variant
                + ",\"kk\":" + variant + ",\"en\":" + variant + "}}";
    }

    private String create(String subject, String json) throws Exception {
        return body(send(post(BASE + "/content"), subject, json).andExpect(status().isCreated())).get("id").asText();
    }

    private static String version(int v) {
        return "{\"version\":" + v + "}";
    }

    @Test
    void anItemIsReviewedByAnotherPersonAndKeepsItsVersionsAndHistory() throws Exception {
        String id = create(AUTHOR, item("", "First"));
        String path = BASE + "/content/" + id;
        send(post(path + "/approve"), APPROVER, version(1)).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        send(post(path + "/submit"), AUTHOR, version(1)).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("review_required"));
        send(post(path + "/approve"), AUTHOR, version(1)).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("self_approval"));
        send(post(path + "/approve"), "content-manager", version(1)).andExpect(status().isForbidden());
        send(post(path + "/approve"), "agent:copywriter", version(1)).andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("agent_not_permitted"));
        // Whoever rewrote the text is an author too, and an edit starts the review again.
        send(put(path), APPROVER, item("\"expectedVersion\":1,", "Second")).andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("draft")).andExpect(jsonPath("$.version").value(2));
        send(put(path), AUTHOR, item("\"expectedVersion\":1,", "Stale")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("version_conflict"));
        send(post(path + "/submit"), AUTHOR, version(2)).andExpect(status().isOk());
        send(post(path + "/approve"), APPROVER, version(2)).andExpect(status().isForbidden());
        send(post(path + "/approve"), "ctl", version(1)).andExpect(status().isConflict());
        send(post(path + "/approve"), "ctl", version(2)).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("approved"))
                .andExpect(jsonPath("$.decidedBy").value("ctl")).andExpect(jsonPath("$.externallyPublished").value(false));
        LocalDate day = LocalDate.now().plusDays(3);
        send(post(path + "/schedule"), AUTHOR, "{\"version\":2,\"date\":\"2020-01-01\"}").andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.code").value("date_in_past"));
        send(post(path + "/schedule"), AUTHOR, "{\"version\":2,\"date\":\"" + day + "\"}").andExpect(status().isOk())
                .andExpect(jsonPath("$.status").value("scheduled")).andExpect(jsonPath("$.scheduledOn").value(day.toString()));
        mvc.perform(get(BASE + "/content?status=scheduled&city=almaty&scheduledFrom=" + day + "&scheduledTo=" + day).with(op("content-reader")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[?(@.id=='" + id + "')]").exists());
        send(post(path + "/unschedule"), AUTHOR, "{}").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("approved"));
        send(post(path + "/archive"), AUTHOR, "{}").andExpect(status().isOk()).andExpect(jsonPath("$.status").value("archived"));
        send(put(path), AUTHOR, item("\"expectedVersion\":2,", "Late")).andExpect(status().isConflict());
        mvc.perform(get(path + "/versions?limit=1").with(op("content-reader"))).andExpect(jsonPath("$.total").value(2))
                .andExpect(jsonPath("$.items.length()").value(1)).andExpect(jsonPath("$.items[0].variants.kk.body").value("Second"));
        mvc.perform(get(path + "/history").with(op("content-reader"))).andExpect(jsonPath("$.total").value(8))
                .andExpect(jsonPath("$.items[0].action").value("archive")).andExpect(jsonPath("$.items[7].action").value("create"));
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE resource_id = :id AND action LIKE 'marketing.content.%'")
                .param("id", id).query(Long.class).single()).isEqualTo(8L);
        assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_content_version SET name = 'x' WHERE item_id = CAST(:id AS uuid)").param("id", id).update())
                .hasMessageContaining("append-only");
    }

    @Test
    void writingNeedsPermissionValidLinksAndAllLanguagesAndAStopHoldsTheCalendar() throws Exception {
        for (String role : new String[] {"consumer", "business", "pro"}) {
            mvc.perform(get(BASE + "/content").with(BookingApiTest.as("x", role))).andExpect(status().isForbidden());
        }
        send(post(BASE + "/content"), "content-reader", item("", "x")).andExpect(status().isForbidden());
        send(post(BASE + "/content"), "agent:copywriter", item("", "x")).andExpect(status().isForbidden());
        send(post(BASE + "/content"), AUTHOR, item("", "x").replace("almaty", "nowhere")).andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.code").value("unknown_city"));
        send(post(BASE + "/content"), AUTHOR, item("\"campaignId\":\"00000000-0000-4000-8000-000000000009\",", "x"))
                .andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("unknown_campaign"));
        send(post(BASE + "/content"), AUTHOR, item("", "x".repeat(2201))).andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.code").value("text_too_long"));
        mvc.perform(get(BASE + "/content?limit=101").with(op(AUTHOR))).andExpect(status().isBadRequest());
        String partial = create(AUTHOR, "{\"type\":\"ad_text\",\"name\":\"a\",\"variants\":{\"ru\":{\"title\":\"t\",\"body\":\"b\"}}}");
        send(post(BASE + "/content/" + partial + "/submit"), AUTHOR, version(1)).andExpect(status().isUnprocessableContent())
                .andExpect(jsonPath("$.code").value("languages_required"));
        String id = create(AUTHOR, item("", "x"));
        send(post(BASE + "/content/" + id + "/submit"), AUTHOR, version(1)).andExpect(status().isOk());
        send(post(BASE + "/content/" + id + "/approve"), APPROVER, version(1)).andExpect(status().isOk());
        send(post(BASE + "/emergency-stop/engage"), "ctl", "{\"reason\":\"content test\"}").andExpect(status().isOk());
        try {
            send(post(BASE + "/content/" + id + "/schedule"), AUTHOR, "{\"version\":1,\"date\":\"2099-01-01\"}")
                    .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("emergency_stop"));
        } finally {
            send(post(BASE + "/emergency-stop/release"), "ctl", "{\"reason\":\"content test\"}").andExpect(status().isOk());
        }
    }

    private void aiFlag(boolean on) throws Exception {
        send(put(BASE + "/flags/marketing.ai"), "ctl", "{\"enabled\":" + on + "}").andExpect(status().isOk());
    }

    private String task(String agent, String action) throws Exception {
        return body(send(post(BASE + "/ai/agents/" + agent + "/tasks"), AUTHOR, "{\"action\":\"" + action + "\",\"brief\":\"Post about cleaning\"}")
                .andExpect(status().isCreated())).get("id").asText();
    }

    private double count(String name, String... tags) {
        var counter = meters.find(name).tags(tags).counter();
        return counter == null ? 0 : counter.count();
    }

    @Test
    void anAgentDraftIsStoredReviewedByAPersonAndBecomesALibraryDraftOnce() throws Exception {
        double tasks = count("zangar.marketing.ai.agent_tasks", "agent", "copywriter", "status", "SUCCEEDED");
        aiFlag(true);
        String id;
        String advice;
        try {
            id = task("copywriter", "copy_draft");
            advice = task("analyst", "metrics_summary");
        } finally {
            aiFlag(false);
        }
        String path = BASE + "/ai/agent-tasks/" + id;
        assertThat(count("zangar.marketing.ai.agent_tasks", "agent", "copywriter", "status", "SUCCEEDED")).isEqualTo(tasks + 1);
        mvc.perform(get(BASE + "/ai/agent-tasks?agent=copywriter&reviewStatus=PENDING&limit=100").with(op("content-reader")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[?(@.id=='" + id + "')].status").value("SUCCEEDED"));
        String convert = "{\"type\":\"social_post\",\"locale\":\"ru\",\"name\":\"From agent\",\"title\":\"Cleaning\"}";
        send(post(path + "/content"), AUTHOR, convert).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_approved"));
        send(post(path + "/approve"), "content-manager", "{}").andExpect(status().isForbidden());
        for (AgentCatalog.Agent agent : AgentCatalog.agents()) {
            operator(agent.principal(), "marketing_admin");
            send(post(path + "/approve"), agent.principal(), "{}").andExpect(status().isForbidden())
                    .andExpect(jsonPath("$.code").value("agent_not_permitted"));
        }
        send(post(BASE + "/ai/agent-tasks/" + advice + "/approve"), APPROVER, "{}").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("not_reviewable"));
        send(post(path + "/approve"), APPROVER, "{\"note\":\"ok\"}").andExpect(status().isOk())
                .andExpect(jsonPath("$.reviewStatus").value("APPROVED")).andExpect(jsonPath("$.reviewedBy").value(APPROVER));
        send(post(path + "/reject"), APPROVER, "{}").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_reviewed"));
        String itemId = body(send(post(path + "/content"), APPROVER, convert).andExpect(status().isCreated())
                .andExpect(jsonPath("$.status").value("draft")).andExpect(jsonPath("$.sourceTaskId").value(id))).get("id").asText();
        send(post(path + "/content"), APPROVER, convert).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_converted"));
        mvc.perform(get(path).with(op("content-reader"))).andExpect(jsonPath("$.contentItemId").value(itemId));
        // The person who asked the agent counts as an author of the library item.
        send(put(BASE + "/content/" + itemId), "content-manager", item("\"expectedVersion\":1,", "Edited")).andExpect(status().isOk());
        send(post(BASE + "/content/" + itemId + "/submit"), "content-manager", version(2)).andExpect(status().isOk());
        send(post(BASE + "/content/" + itemId + "/approve"), AUTHOR, version(2)).andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("self_approval"));
        send(post(BASE + "/content/" + itemId + "/approve"), "ctl", version(2)).andExpect(status().isOk());
        assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_ai_agent_task SET output = 'x' WHERE id = CAST(:id AS uuid)").param("id", id).update())
                .hasMessageContaining("immutable");
    }

    @Test
    void aFailedDraftIsNotInTheReviewQueue() throws Exception {
        String failed = java.util.UUID.randomUUID().toString();
        jdbc.sql("""
                INSERT INTO mkt_ai_agent_task (id, agent, action, status, brief_redacted, requires_approval, injection_suspected,
                                               failure_code, requested_by, review_status)
                VALUES (CAST(:id AS uuid), 'copywriter', 'copy_draft', 'FAILED', 'b', true, false, 'provider_unavailable', 'x', 'PENDING')""")
                .param("id", failed).update();
        mvc.perform(get(BASE + "/ai/agent-tasks?reviewStatus=PENDING&limit=100").with(op("content-reader")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[?(@.id=='" + failed + "')]").isEmpty());
        mvc.perform(get(BASE + "/ai/agent-tasks?status=FAILED&limit=100").with(op("content-reader")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[?(@.id=='" + failed + "')]").isNotEmpty());
    }

    @Test
    void messageDryRunsAndSpendGateRefusalsAreCounted() throws Exception {
        String dryRuns = "zangar.marketing.message.dry_runs";
        double before = count(dryRuns, "channel", "email");
        send(post(BASE + "/providers/email/dry-run"), "ctl", "{}").andExpect(status().isOk());
        assertThat(count(dryRuns, "channel", "email")).isEqualTo(before + 1);
        String campaign = body(send(post(BASE + "/campaigns"), "ctl",
                "{\"name\":\"gate\",\"objective\":\"acquisition\",\"channel\":\"google_ads\",\"startsAt\":\"2099-01-01T00:00:00Z\",\"endsAt\":\"2099-02-01T00:00:00Z\"}")
                .andExpect(status().isCreated())).get("id").asText();
        send(post(BASE + "/campaigns/" + campaign + "/submit"), "ctl", "{}").andExpect(status().isOk());
        send(post(BASE + "/campaigns/" + campaign + "/approve"), APPROVER, "{}").andExpect(status().isOk());
        send(post(BASE + "/campaigns/" + campaign + "/actions/schedule"), "ctl", "{}").andExpect(status().isOk());
        double refusals = meters.find("zangar.marketing.spend_gate.refusals").counters().stream().mapToDouble(c -> c.count()).sum();
        send(post(BASE + "/campaigns/" + campaign + "/actions/launch"), "ctl", "{}").andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("paid_ads_disabled"));
        assertThat(meters.find("zangar.marketing.spend_gate.refusals").counters().stream().mapToDouble(c -> c.count()).sum())
                .isEqualTo(refusals + 1);
    }
}
