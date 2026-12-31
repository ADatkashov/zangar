package com.zangar.aitower;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** The orchestration rules end to end over HTTP against real PostgreSQL. The runtime here is the test itself. */
@SpringBootTest(properties = {"zangar.ai-tower.retry-backoff=0s", "zangar.ai-tower.max-attempts=2",
        "zangar.ai-tower.daily-run-limit=1000",
        "zangar.ai-tower.recovery-interval=1h"})
@AutoConfigureMockMvc
class OrchestrationTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired ObjectMapper json;
    @Autowired JdbcClient jdbc;
    @Autowired List<ApplicationRunner> seeds;
    @Autowired ApplicationArguments arguments;

    record Reply(int status, JsonNode body) {}

    private String runner;

    @BeforeEach void reset() throws Exception {
        jdbc.sql("TRUNCATE review, approval, message, decision, observation, run, task_dependency, task, principal, agent CASCADE").update();
        jdbc.sql("UPDATE control_state SET emergency_stop = false").update();
        for (var seed : seeds) seed.run(arguments);
        runner = issue("runner-a", "ZANGAR-QA", "ZANGAR-DB");
    }

    // ---- helpers

    private Reply call(String token, String method, String path, Object body) throws Exception {
        var request = switch (method) {
            case "GET" -> get(path);
            case "DELETE" -> delete(path);
            default -> post(path);
        };
        if (token != null) request.header("Authorization", "Bearer " + token);
        if (body != null) request.contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsString(body));
        var response = mvc.perform(request).andReturn().getResponse();
        String text = response.getContentAsString();
        return new Reply(response.getStatus(), text.isBlank() ? null : json.readTree(text));
    }

    private Reply owner(String method, String path, Object body) throws Exception {
        return call(OWNER_TOKEN, method, "/api/v1/control" + path, body);
    }

    private Reply asRunner(String path, Object body) throws Exception {
        return call(runner, "POST", "/api/v1/runner" + path, body);
    }

    private String issue(String name, String... agents) throws Exception {
        return owner("POST", "/runners", Map.of("name", name, "agentIds", List.of(agents))).body().get("token").asString();
    }

    private Reply reviewBy(String token, String agent, String taskId, Map<String, ?> verdict) throws Exception {
        return call(token, "POST", "/api/v1/runner/agents/" + agent + "/tasks/" + taskId + "/review", verdict);
    }

    private String task(String title, String agent, Object... more) throws Exception {
        var body = new java.util.HashMap<String, Object>(Map.of("type", "TASK", "title", title, "assigneeId", agent));
        for (int i = 0; i < more.length; i += 2) body.put((String) more[i], more[i + 1]);
        var reply = owner("POST", "/tasks", body);
        assertEquals(200, reply.status(), String.valueOf(reply.body()));
        return reply.body().get("id").asString();
    }

    private JsonNode claim() throws Exception {
        var reply = asRunner("/claim", null);
        return reply.status() == 204 ? null : reply.body();
    }

    private String lease(JsonNode a) { return a.get("leaseToken").asString(); }

    private Reply ack(JsonNode a) throws Exception {
        return asRunner("/runs/" + a.get("runId").asString() + "/ack", Map.of("leaseToken", lease(a), "sessionId", "s-1"));
    }

    private Reply finish(JsonNode a, boolean ok, List<String> evidence) throws Exception {
        return asRunner("/runs/" + a.get("runId").asString() + "/finish", Map.of("leaseToken", lease(a), "outcome",
                Map.of("succeeded", ok, "cancelled", false, "summary", "done", "evidence", evidence)));
    }

    private JsonNode details(String id) throws Exception { return owner("GET", "/tasks/" + id, null).body(); }

    private String status(String id) throws Exception { return details(id).get("task").get("status").asString(); }

    private JsonNode agent(String id) throws Exception { return owner("GET", "/agents/" + id, null).body().get("state"); }

    // ---- tests

    @Test void organisationHasTwentyAgentsAndNobodyIsInventedAsRunning() throws Exception {
        var agents = owner("GET", "/agents", null).body();
        assertEquals(20, agents.size());
        assertEquals("NOT_CONNECTED", agent("ZANGAR-CEO").get("link").asString());
        assertEquals("MANUAL_HANDOFF", agent("ZANGAR-CLIENT").get("link").asString());
        assertEquals("UNCONNECTED", agent("ZANGAR-CLIENT").get("status").asString());
        assertEquals("NOT_CONNECTED", agent("ZANGAR-QA").get("link").asString(), "a token alone is not a connection");
        claim();
        assertEquals("CONNECTED_UNPROVEN", agent("ZANGAR-QA").get("link").asString(), "no confirmed task yet");
    }

    @Test void apiIsClosedAndRolesAreSeparate() throws Exception {
        assertEquals(401, call(null, "GET", "/api/v1/control/agents", null).status());
        assertEquals(401, call("wrong", "GET", "/api/v1/control/agents", null).status());
        assertEquals(403, call(runner, "GET", "/api/v1/control/agents", null).status());
        assertEquals(403, call(OWNER_TOKEN, "POST", "/api/v1/runner/claim", null).status());
        assertEquals(200, owner("DELETE", "/runners/runner-a", null).status());
        assertEquals(401, asRunner("/claim", null).status());
    }

    @Test void deliveryIsConfirmedAndAcceptanceNeedsEvidenceAndAnIndependentReviewer() throws Exception {
        String id = task("Run tests", "ZANGAR-QA");
        var a = claim();
        assertEquals("IN_PROGRESS", status(id));
        assertEquals("RUNNING", agent("ZANGAR-QA").get("status").asString());
        assertEquals(409, finish(a, true, List.of("log")).status(), "no result before acknowledgement");
        assertEquals(200, ack(a).status());
        assertEquals("MANAGED", agent("ZANGAR-QA").get("link").asString());
        assertEquals(200, finish(a, true, List.of()).status());
        assertEquals("IN_REVIEW", status(id));
        assertEquals(409, owner("POST", "/tasks/" + id + "/review", Map.of("approve", true)).status(), "no evidence");
        assertEquals(403, asRunner("/agents/ZANGAR-QA/tasks/" + id + "/review", Map.of("approve", true)).status());
        assertEquals(403, reviewBy(runner, "ZANGAR-DB", id, Map.of("approve", true)).status(),
                "a second agent id of the same runtime is not independent");
        String reviewer = issue("runner-b", "ZANGAR-DB");
        assertEquals(200, reviewBy(reviewer, "ZANGAR-DB", id, Map.of("approve", false, "note", "attach the log")).status());
        assertEquals("ASSIGNED", status(id), "rejected work returns to the assignee");
        var again = claim();
        assertEquals("s-1", again.get("previousSessionId").asString(), "the same runner resumes its session");
        assertEquals("attach the log", again.get("feedback").asString());
        ack(again);
        finish(again, true, List.of("build/report.txt"));
        assertEquals(200, finish(again, true, List.of("build/report.txt")).status(), "repeated report is idempotent");
        assertEquals(200, reviewBy(reviewer, "ZANGAR-DB", id, Map.of("approve", true)).status());
        assertEquals("ACCEPTED", status(id));
        assertEquals(200, owner("POST", "/tasks/" + id + "/move", Map.of("status", "DONE")).status());
        assertEquals(409, owner("POST", "/tasks/" + id + "/assign", Map.of("agentId", "ZANGAR-QA")).status());
    }

    @Test void dependentWorkWaitsAndCyclesAreRefused() throws Exception {
        String first = task("Schema", "ZANGAR-DB");
        String second = task("Tests", "ZANGAR-QA", "dependsOn", List.of(first));
        assertEquals(409, owner("POST", "/tasks/" + first + "/dependencies", Map.of("dependsOn", second)).status());
        var a = claim();
        assertEquals(first, a.get("task").get("id").asString());
        assertEquals(null, claim(), "the dependent task is not started");
        ack(a);
        finish(a, true, List.of("x"));
        assertEquals(null, claim(), "review is still missing");
        owner("POST", "/tasks/" + first + "/review", Map.of("approve", true));
        assertEquals(second, claim().get("task").get("id").asString());
    }

    @Test void independentWorkRunsInParallelButNotOnTheSameFiles() throws Exception {
        task("A", "ZANGAR-QA", "resources", List.of("apps/zangar_control/"));
        task("B", "ZANGAR-DB", "resources", List.of("apps/zangar_control/lib/main.dart"));
        task("C", "ZANGAR-DB", "resources", List.of("docs/database/"));
        assertEquals("A", claim().get("task").get("title").asString());
        assertEquals("C", claim().get("task").get("title").asString(), "B waits for the files held by A");
        assertEquals(null, claim(), "parallel limit");
    }

    @Test void aLostRuntimeLosesTheLeaseAndTheTaskIsRetriedThenParked() throws Exception {
        String id = task("Flaky", "ZANGAR-QA");
        var a = claim();
        jdbc.sql("UPDATE run SET lease_until = now() - interval '1 second'").update();
        var b = claim();
        assertNotEquals(a.get("runId").asString(), b.get("runId").asString());
        assertEquals(409, finish(a, true, List.of("late")).status(), "stale lease");
        finish(b, false, List.of());
        assertEquals("BLOCKED", status(id));
        assertTrue(details(id).get("task").get("blocker").asString().startsWith("failed after 2"));
    }

    @Test void paidAndProductionWorkNeedsASingleUseApproval() throws Exception {
        String paid = task("Buy a server", "ZANGAR-QA", "risk", "PAID");
        assertEquals(null, claim());
        var approval = owner("GET", "/approvals", null).body().get(0);
        String approvalId = approval.get("id").asString();
        assertEquals(200, owner("POST", "/approvals/" + approvalId, Map.of("approve", true, "limitUsd", 5)).status());
        assertEquals(409, owner("POST", "/approvals/" + approvalId, Map.of("approve", true)).status());
        var a = claim();
        assertEquals(paid, a.get("task").get("id").asString());
        ack(a);
        finish(a, false, List.of());
        assertEquals(400, asRunner("/agents/ZANGAR-QA/messages", Map.of("recipient", "ZANGAR-DB", "type", "HANDOFF",
                "subject", "s", "body", "b")).status(), "a bad request is not reported as unauthorized");
        assertEquals("BLOCKED", status(paid), "risky work is never retried automatically");
        assertEquals(200, owner("POST", "/tasks/" + paid + "/assign", Map.of("agentId", "ZANGAR-QA")).status());
        var renewed = owner("GET", "/approvals", null).body().get(0);
        assertEquals("PENDING", renewed.get("status").asString(), "a new attempt asks again");
        owner("POST", "/approvals/" + renewed.get("id").asString(), Map.of("approve", true, "limitUsd", 5));
        jdbc.sql("UPDATE approval SET expires_at = now() - interval '1 second' WHERE status = 'APPROVED'").update();
        assertEquals(null, claim(), "an expired approval admits nothing");
        assertEquals("PENDING", owner("GET", "/approvals", null).body().get(0).get("status").asString());
        owner("POST", "/tasks/" + paid + "/cancel", null);

        String prod = task("Deploy to production", "ZANGAR-DB", "risk", "PRODUCTION");
        var second = owner("GET", "/approvals", null).body().get(0);
        owner("POST", "/approvals/" + second.get("id").asString(), Map.of("approve", false));
        assertEquals(null, claim(), "a refusal blocks");
        assertEquals("ASSIGNED", status(prod));
        assertEquals("REJECTED", owner("GET", "/approvals", null).body().get(0).get("status").asString(),
                "a refusal is not asked again by itself");
    }

    @Test void emergencyStopAndCancelStopWork() throws Exception {
        String id = task("Long", "ZANGAR-QA");
        var a = claim();
        ack(a);
        String run = "/runs/" + a.get("runId").asString();
        assertEquals(false, asRunner(run + "/heartbeat", Map.of("leaseToken", lease(a))).body().get("cancel").asBoolean());
        owner("POST", "/emergency-stop", Map.of("on", true, "reason", "test"));
        assertEquals(true, asRunner(run + "/heartbeat", Map.of("leaseToken", lease(a))).body().get("cancel").asBoolean());
        task("Other", "ZANGAR-DB");
        assertEquals(null, claim());
        owner("POST", "/emergency-stop", Map.of("on", false));
        assertEquals(200, owner("POST", "/tasks/" + id + "/cancel", null).status());
        // Even a runtime that reports a plain failure does not bring a stopped task back.
        finish(a, false, List.of());
        assertEquals("BLOCKED", status(id));
        assertEquals(200, owner("POST", "/tasks/" + id + "/assign", Map.of("agentId", "ZANGAR-QA")).status());
        a = claim();
        ack(a);
        run = "/runs/" + a.get("runId").asString();
        assertEquals(200, owner("POST", "/tasks/" + id + "/cancel", null).status());
        asRunner(run + "/finish", Map.of("leaseToken", lease(a), "outcome", Map.of("succeeded", false, "cancelled", true)));
        assertEquals("BLOCKED", status(id));
        assertEquals(200, owner("POST", "/tasks/" + id + "/assign", Map.of("agentId", "ZANGAR-QA")).status());
        assertEquals("ASSIGNED", status(id), "resumed");
    }

    @Test void messagesAreIdempotentScopedAndAcknowledged() throws Exception {
        var mail = Map.of("recipient", "ZANGAR-DB", "type", "HANDOFF", "subject", "s", "body", "b", "idempotencyKey", "k1");
        var sent = asRunner("/agents/ZANGAR-QA/messages", mail).body();
        assertEquals(sent.get("id"), asRunner("/agents/ZANGAR-QA/messages", mail).body().get("id"));
        assertEquals(403, asRunner("/agents/ZANGAR-CTO/messages", mail).status());
        var inbox = call(runner, "GET", "/api/v1/runner/agents/ZANGAR-DB/inbox", null).body();
        assertEquals(1, inbox.size());
        assertEquals(200, asRunner("/agents/ZANGAR-DB/inbox/" + sent.get("id").asString() + "/ack", null).status());
        assertEquals(0, call(runner, "GET", "/api/v1/runner/agents/ZANGAR-DB/inbox", null).body().size());

        String previous = sent.get("id").asString();
        int lastStatus = 200;
        for (int i = 0; i < 9 && lastStatus == 200; i++) {
            var reply = asRunner("/agents/ZANGAR-QA/messages", Map.of("recipient", "ZANGAR-DB", "type", "QUESTION",
                    "subject", "s", "body", "b", "replyTo", previous, "idempotencyKey", "loop" + i));
            lastStatus = reply.status();
            if (lastStatus == 200) previous = reply.body().get("id").asString();
        }
        assertEquals(409, lastStatus, "reply chains are bounded");
    }

    @Test void decisionsAreRoutedOnceAndOwnerMattersStayWithTheOwner() throws Exception {
        var question = Map.of("category", "BUDGET", "question", "May we pay for CI minutes?", "context", "c",
                "options", List.of("yes", "no"));
        var asked = asRunner("/agents/ZANGAR-QA/decisions", question).body();
        assertEquals("OWNER", asked.get("responsible").asString());
        String id = asked.get("id").asString();
        assertEquals(403, asRunner("/agents/ZANGAR-QA/decisions/" + id + "/answer", Map.of("answer", "yes")).status());
        assertEquals(200, owner("POST", "/decisions/" + id + "/answer", Map.of("answer", "no")).status());
        assertEquals(409, owner("POST", "/decisions/" + id + "/answer", Map.of("answer", "yes")).status());
        var again = asRunner("/agents/ZANGAR-DB/decisions", Map.of("category", "BUDGET",
                "question", "may we pay for ci minutes", "context", "c", "options", List.of())).body();
        assertEquals("no", again.get("answer").asString(), "an answered question is not asked again");
        var database = asRunner("/agents/ZANGAR-QA/decisions", Map.of("category", "DATABASE", "question", "Index?",
                "context", "c", "options", List.of())).body();
        assertEquals("ZANGAR-DB", database.get("responsible").asString());
        String path = "/api/v1/runner/agents/ZANGAR-DB/decisions/" + database.get("id").asString() + "/answer";
        assertEquals(403, call(runner, "POST", path, Map.of("answer", "yes")).status(), "asked by the same runtime");
        assertEquals(200, call(issue("runner-b", "ZANGAR-DB"), "POST", path, Map.of("answer", "yes")).status());
    }

    @Test void aPlanBecomesBoundedSubtasksThatDoNotStartByThemselves() throws Exception {
        String epic = owner("POST", "/tasks", Map.of("type", "EPIC", "title", "Beauty booking")).body().get("id").asString();
        var steps = List.of(
                Map.of("key", "req", "type", "STORY", "title", "Requirements"),
                Map.of("key", "db", "type", "TASK", "title", "Schema", "dependsOn", List.of("req")));
        var plan = owner("POST", "/tasks/" + epic + "/plan", Map.of("steps", steps));
        assertEquals(200, plan.status());
        assertEquals("PLANNED", plan.body().get(1).get("status").asString());
        assertEquals(null, claim());
        var cyclic = List.of(
                Map.of("key", "a", "type", "TASK", "title", "A", "dependsOn", List.of("b")),
                Map.of("key", "b", "type", "TASK", "title", "B", "dependsOn", List.of("a")));
        int before = owner("GET", "/tasks", null).body().size();
        assertEquals(409, owner("POST", "/tasks/" + epic + "/plan", Map.of("steps", cyclic)).status());
        assertEquals(before, owner("GET", "/tasks", null).body().size(), "a refused plan leaves nothing");
    }

    @Test void overviewShowsUnknownUntilASourceReportsAndAuditCannotBeChanged() throws Exception {
        var overview = owner("GET", "/overview", null).body();
        assertEquals("UNKNOWN", overview.get("mainCi").asString());
        assertEquals("UNKNOWN", overview.get("openPullRequests").asString());
        owner("POST", "/observations", Map.of("source", "github", "kind", "main_ci", "items", List.of(Map.of(
                "subject", "main", "ref", "abc", "state", "SUCCESS", "summary", "", "observedAt", "2020-01-01T00:00:00Z"))));
        assertEquals("STALE", owner("GET", "/overview", null).body().get("mainCi").asString());
        owner("POST", "/observations", Map.of("source", "sessions", "kind", "session", "items", List.of(Map.of(
                "subject", "ZANGAR-CLIENT", "ref", "x", "state", "working", "summary", "",
                "observedAt", java.time.Instant.now().toString()))));
        assertEquals("MANUAL_HANDOFF", agent("ZANGAR-CLIENT").get("link").asString());
        assertEquals("UNKNOWN", agent("ZANGAR-CLIENT").get("status").asString(), "observed is not RUNNING");
        assertThrows(Exception.class, () -> jdbc.sql("DELETE FROM audit_log").update());
        assertTrue(owner("GET", "/audit", null).body().size() > 0);
    }
}
