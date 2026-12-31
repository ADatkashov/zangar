package com.zangar.homeservices;

import com.zangar.homeservices.marketing.application.AutomationScheduler;
import com.zangar.homeservices.notifications.domain.PushProvider;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CopyOnWriteArrayList;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** Automation engine: triggers, versioning, consent, at-most-once, dry run, emergency stop, retry to dead letter, tasks. */
@SpringBootTest
@AutoConfigureMockMvc
@Import(MarketingAutomationTest.Stub.class)
@TestPropertySource(properties = {"zangar.marketing.automation-scheduler-enabled=true",
        "zangar.marketing.automation-initial-ms=86400000", "zangar.marketing.automation-ms=86400000"})
class MarketingAutomationTest extends IntegrationBase {
    static final List<String> SENT = new CopyOnWriteArrayList<>();
    static final AtomicReference<PushProvider.Result> RESULT = new AtomicReference<>(PushProvider.Result.SENT);
    static final AtomicReference<Runnable> ON_SEND = new AtomicReference<>();

    @TestConfiguration
    static class Stub {
        @Bean PushProvider automationStubProvider() {
            return (token, content, data) -> {
                SENT.add(token);
                Runnable r = ON_SEND.getAndSet(null);
                if (r != null) r.run();
                return RESULT.get();
            };
        }
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("automation");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired AutomationScheduler scheduler;
    @Autowired io.micrometer.core.instrument.MeterRegistry meters;

    private static final String CTL = "/api/v1/control/marketing";
    private static final String AUTO = CTL + "/automations";

    @BeforeEach void reset() throws Exception {
        SENT.clear();
        RESULT.set(PushProvider.Result.SENT);
        ON_SEND.set(null);
        jdbc.sql("UPDATE mkt_automation SET enabled = false").update();
        jdbc.sql("DELETE FROM order_draft").update();
        call(post(AUTO + "/resume-all"), 200);
        flag("marketing.push", true);
        flag("marketing.automation", true);
    }

    private void flag(String key, boolean on) throws Exception {
        call(put(CTL + "/flags/" + key).contentType("application/json").content("{\"enabled\":" + on + "}"), 200);
    }

    private JsonNode call(MockHttpServletRequestBuilder request, int expected) throws Exception {
        var response = mvc.perform(request.with(BookingApiTest.control())).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
        String body = response.getContentAsString();
        return body.isEmpty() ? null : BookingApiTest.JSON.readTree(body);
    }

    private JsonNode send(MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        return call(request.contentType("application/json").content(body), expected);
    }

    private UUID offer(boolean active) {
        UUID partner = partner();
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, master_name, active)
                VALUES (:id, :p, 'almaty', 't', 's', 1, 'm', :a)""").param("id", id).param("p", partner).param("a", active).update();
        return id;
    }

    private UUID partner() {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner (id, name, created_at) VALUES (:id, 'p', now() - interval '1 hour')").param("id", id).update();
        return id;
    }

    private String user(boolean consent) {
        String s = "auto-" + UUID.randomUUID();
        if (consent) jdbc.sql("INSERT INTO mkt_consent (subject, channel, granted) VALUES (:s, 'push', true)").param("s", s).update();
        jdbc.sql("INSERT INTO mkt_delivery_pref (subject, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, 0, 0, 7)").param("s", s).update();
        UUID device = UUID.randomUUID();
        jdbc.sql("INSERT INTO notification_device(id,subject,app,installation_id,token,locale,updated_at) VALUES (:id,:s,'client',:id,:t,'ru',now())")
                .param("id", device).param("s", s).param("t", token(s)).update();
        return s;
    }

    private static String token(String subject) {
        return subject.repeat(3);
    }

    private void draft(String subject, UUID offer) {
        jdbc.sql("INSERT INTO order_draft (owner_subject, offer_id, payload, updated_at) VALUES (:s, :o, '{}'::jsonb, now() - interval '1 hour')")
                .param("s", subject).param("o", offer).update();
    }

    private UUID campaign(String audience) {
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO mkt_campaign (id, name, objective, channel, status, approval_status, audience, creative, created_by)
                VALUES (:id, 'auto', 'retention', 'push', 'ACTIVE', 'approved', CAST(:a AS jsonb), CAST(:c AS jsonb), 'test')""")
                .param("id", id).param("a", audience).param("c", "{\"title\":\"t\",\"body\":\"b\"}").update();
        return id;
    }

    private static String pushDefinition(String trigger, UUID campaign) {
        return "{\"trigger\":\"" + trigger + "\",\"conditions\":{\"all\":[]},\"action\":{\"type\":\"push\",\"campaignId\":\"" + campaign + "\"}}";
    }

    private static String taskDefinition(String trigger) {
        return "{\"trigger\":\"" + trigger + "\",\"conditions\":{\"all\":[]},\"action\":{\"type\":\"task\",\"taskTitle\":\"Call the business\"}}";
    }

    private String create(String definition) throws Exception {
        return send(post(AUTO), "{\"name\":\"a\",\"definition\":" + definition + "}", 201).get("automation").get("id").asText();
    }

    private String live(String definition) throws Exception {
        String id = create(definition);
        call(post(AUTO + "/" + id + "/publish"), 200);
        call(post(AUTO + "/" + id + "/enable"), 200);
        return id;
    }

    private String checkout() throws Exception {
        return live(pushDefinition("checkout_not_completed", campaign("{\"automation\":true}")));
    }

    private JsonNode run(String id) throws Exception {
        return call(post(AUTO + "/" + id + "/run"), 200);
    }

    private long count(String sql, String id) {
        return jdbc.sql(sql).param("a", UUID.fromString(id)).query(Long.class).single();
    }

    private long jobs(String id) {
        return count("SELECT count(*) FROM mkt_automation_job WHERE automation_id = :a", id);
    }

    private void makeDue(String id) {
        jdbc.sql("UPDATE mkt_automation_job SET next_attempt_at = now() - interval '1 second' WHERE automation_id = :a AND status = 'pending'")
                .param("a", UUID.fromString(id)).update();
    }

    @Test void specialistScenarioSendsToTheProAppOnceAndRefusesACustomerCampaign() throws Exception {
        String s = user(true); // a customer with client consent and a client device
        jdbc.sql("INSERT INTO specialist (id, partner_id, subject, name) VALUES (:id, :p, :s, 'x')")
                .param("id", UUID.randomUUID()).param("p", partner()).param("s", s).update();
        UUID device = UUID.randomUUID();
        jdbc.sql("INSERT INTO notification_device(id,subject,app,installation_id,token,locale,updated_at) VALUES (:id,:s,'pro',:id,:t,'ru',now())")
                .param("id", device).param("s", s).param("t", "pro-" + s).update();
        jdbc.sql("INSERT INTO mkt_audience_consent (subject, audience, channel, granted, updated_at) VALUES (:s, 'PRO', 'push', true, now() - interval '1 hour')")
                .param("s", s).update();
        jdbc.sql("INSERT INTO mkt_audience_delivery_pref (subject, audience, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, 'PRO', 0, 0, 7)")
                .param("s", s).update();

        String wrong = create(pushDefinition("specialist_consented_no_jobs", campaign("{\"automation\":true}")));
        call(post(AUTO + "/" + wrong + "/publish"), 409);

        String id = live(pushDefinition("specialist_consented_no_jobs", campaign("{\"automation\":true,\"recipients\":\"PRO\"}")));
        assertThat(run(id).get("sent").asInt()).isEqualTo(1);
        assertThat(SENT).containsExactly("pro-" + s);
        SENT.clear();
        assertThat(run(id).get("sent").asInt()).isZero();
        assertThat(SENT).isEmpty();
    }

    @Test void dryRunSendsAndWritesNothingAndRunRespectsConsentOnce() throws Exception {
        UUID offer = offer(true);
        List<String> consented = new ArrayList<>();
        for (int i = 0; i < 11; i++) {
            consented.add(user(true));
            draft(consented.get(i), offer);
        }
        String refused = user(false);
        draft(refused, offer);
        String id = checkout();
        long audits = jdbc.sql("SELECT count(*) FROM control_configuration_event").query(Long.class).single();
        JsonNode dry = call(post(AUTO + "/" + id + "/dry-run"), 200);
        assertThat(dry.get("matched").asInt()).isEqualTo(12);
        // 11 of 12 consented: showing it would reveal that exactly one person refused.
        assertThat(dry.hasNonNull("pushConsented")).isFalse();
        assertThat(dry.toString()).doesNotContain("auto-");
        assertThat(SENT).isEmpty();
        assertThat(jobs(id)).isZero();
        assertThat(count("SELECT count(*) FROM mkt_automation_run WHERE automation_id = :a", id)).isZero();
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event").query(Long.class).single()).isEqualTo(audits + 1);

        JsonNode first = run(id);
        assertThat(first.get("enrolled").asInt()).isEqualTo(12);
        assertThat(first.get("sent").asInt()).isEqualTo(11);
        assertThat(first.get("skipped").asInt()).isEqualTo(1);
        assertThat(SENT).containsExactlyInAnyOrderElementsOf(consented.stream().map(MarketingAutomationTest::token).toList());
        assertThat(jdbc.sql("SELECT outcome FROM mkt_automation_job WHERE subject_ref = :s").param("s", refused).query(String.class).single())
                .isEqualTo("no_consent");
        SENT.clear();
        JsonNode again = run(id);
        assertThat(again.get("enrolled").asInt()).isZero();
        assertThat(again.get("sent").asInt()).isZero();
        assertThat(SENT).isEmpty();
        assertThat(call(get(AUTO + "/" + id + "/runs"), 200)).hasSize(1);
    }

    @Test void concurrentRunsSendOnce() throws Exception {
        UUID offer = offer(true);
        for (int i = 0; i < 20; i++) draft(user(true), offer);
        String id = checkout();
        var runs = new ArrayList<CompletableFuture<Void>>();
        for (int i = 0; i < 4; i++) {
            runs.add(CompletableFuture.runAsync(() -> {
                try {
                    run(id);
                } catch (Exception e) {
                    throw new IllegalStateException(e);
                }
            }));
        }
        runs.forEach(CompletableFuture::join);
        assertThat(SENT).hasSize(20).doesNotHaveDuplicates();
        assertThat(jobs(id)).isEqualTo(20);
    }

    @Test void quietHoursPostponeAndALaterCompletedCheckoutIsDropped() throws Exception {
        UUID offer = offer(true);
        String quiet = user(true);
        ZonedDateTime now = ZonedDateTime.now(ZoneId.of("Asia/Almaty"));
        int m = now.getHour() * 60 + now.getMinute();
        jdbc.sql("UPDATE mkt_delivery_pref SET quiet_start_minute = :a, quiet_end_minute = :b WHERE subject = :s")
                .param("a", (m + 1410) % 1440).param("b", (m + 120) % 1440).param("s", quiet).update();
        draft(quiet, offer);
        String id = checkout();
        assertThat(run(id).get("deferred").asInt()).isEqualTo(1);
        assertThat(SENT).isEmpty();
        assertThat(jdbc.sql("SELECT attempts FROM mkt_automation_job WHERE subject_ref = :s AND next_attempt_at > now() + interval '1 hour'")
                .param("s", quiet).query(Integer.class).single()).isZero();
        jdbc.sql("DELETE FROM order_draft WHERE owner_subject = :s").param("s", quiet).update();
        makeDue(id);
        assertThat(run(id).get("skipped").asInt()).isEqualTo(1);
        assertThat(SENT).isEmpty();
    }

    @Test void emergencyDisableOfOneAndOfAllStopsBeforeTheNextMessage() throws Exception {
        UUID offer = offer(true);
        for (int i = 0; i < 3; i++) draft(user(true), offer);
        String id = checkout();
        ON_SEND.set(() -> jdbc.sql("UPDATE mkt_automation SET enabled = false WHERE id = :a").param("a", UUID.fromString(id)).update());
        assertThat(run(id).get("sent").asInt()).isEqualTo(1);
        assertThat(SENT).hasSize(1);
        call(post(AUTO + "/" + id + "/run"), 409);
        scheduler.tick();
        assertThat(SENT).hasSize(1);

        call(post(AUTO + "/" + id + "/enable"), 200);
        assertThat(call(post(AUTO + "/stop-all"), 200).get("emergencyStop").asBoolean()).isTrue();
        call(post(AUTO + "/" + id + "/run"), 409);
        scheduler.tick();
        assertThat(SENT).hasSize(1);
        call(post(AUTO + "/resume-all"), 200);
        flag("marketing.automation", false);
        scheduler.tick();
        call(post(AUTO + "/" + id + "/run"), 404);
        call(post(AUTO + "/" + id + "/enable"), 404);
        call(post(AUTO + "/" + id + "/disable"), 200);
        call(post(AUTO + "/" + id + "/enable"), 404);
        assertThat(SENT).hasSize(1);
        flag("marketing.automation", true);
        call(post(AUTO + "/" + id + "/enable"), 200);
        scheduler.tick();
        assertThat(SENT).hasSize(3);
    }

    @Test void marketingEmergencyStopPostponesAutomatedMessages() throws Exception {
        draft(user(true), offer(true));
        String id = checkout();
        send(post(CTL + "/emergency-stop/engage"), "{\"reason\":\"test\"}", 200);
        try {
            assertThat(run(id).get("deferred").asInt()).isEqualTo(1);
            assertThat(SENT).isEmpty();
        } finally {
            send(post(CTL + "/emergency-stop/release"), "{\"reason\":\"test over\"}", 200);
        }
        makeDue(id);
        assertThat(run(id).get("sent").asInt()).isEqualTo(1);
        assertThat(SENT).hasSize(1);
    }

    @Test void failedDeliveryIsRetriedWithBackoffThenDeadLetteredAndCanBeRequeued() throws Exception {
        String subject = user(true);
        draft(subject, offer(true));
        String id = checkout();
        RESULT.set(PushProvider.Result.RETRY);
        var deadJobs = meters.get("zangar.marketing.automation.jobs").tag("outcome", "dead").counter();
        var completedRuns = meters.get("zangar.marketing.automation.runs").tag("result", "completed").counter();
        double deadBefore = deadJobs.count();
        double runsBefore = completedRuns.count();
        for (int attempt = 1; attempt <= 5; attempt++) {
            JsonNode r = run(id);
            assertThat(r.get(attempt < 5 ? "failed" : "dead").asInt()).as("attempt " + attempt).isEqualTo(1);
            if (attempt < 5) {
                assertThat(run(id).get("failed").asInt()).as("backoff not elapsed").isZero();
                makeDue(id);
            }
        }
        assertThat(SENT).hasSize(5);
        assertThat(deadJobs.count()).isEqualTo(deadBefore + 1);
        assertThat(completedRuns.count()).isGreaterThanOrEqualTo(runsBefore + 5);
        JsonNode dead = call(get(AUTO + "/dead-letters"), 200);
        assertThat(dead.toString()).doesNotContain(subject).contains("delivery_failed");
        String job = jdbc.sql("SELECT id::text FROM mkt_automation_job WHERE subject_ref = :s").param("s", subject).query(String.class).single();
        RESULT.set(PushProvider.Result.SENT);
        call(post(AUTO + "/dead-letters/" + job + "/requeue"), 204);
        call(post(AUTO + "/dead-letters/" + job + "/requeue"), 404);
        assertThat(run(id).get("sent").asInt()).isEqualTo(1);
        assertThat(SENT).hasSize(6);
    }

    @Test void publishedVersionsAreImmutableAndDefinitionsAreChecked() throws Exception {
        UUID ok = campaign("{\"automation\":true}");
        String id = create(pushDefinition("order_without_review", ok));
        call(post(AUTO + "/" + id + "/enable"), 409);
        call(post(AUTO + "/" + id + "/publish"), 200);
        call(post(AUTO + "/" + id + "/publish"), 409);
        assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_automation_version SET definition = '{}'::jsonb WHERE automation_id = :a")
                .param("a", UUID.fromString(id)).update()).hasMessageContaining("immutable");
        JsonNode edited = send(put(AUTO + "/" + id + "/draft"), "{\"definition\":" + pushDefinition("consented_no_order", ok) + "}", 200);
        assertThat(edited.get("automation").get("draftVersion").asInt()).isEqualTo(2);
        assertThat(edited.get("automation").get("publishedVersion").asInt()).isEqualTo(1);
        assertThat(edited.get("versions").get(1).get("definition").get("trigger").asText()).isEqualTo("order_without_review");

        for (String bad : List.of(pushDefinition("registered_no_order", ok), pushDefinition("business_without_services", ok),
                taskDefinition("order_without_review"), pushDefinition("inactive_customer", ok),
                "{\"trigger\":\"order_without_review\",\"conditions\":{\"all\":[{\"field\":\"1;DROP\",\"op\":\"eq\",\"value\":1}]},\"action\":{\"type\":\"push\",\"campaignId\":\"" + ok + "\"}}")) {
            send(post(AUTO), "{\"name\":\"a\",\"definition\":" + bad + "}", 422);
        }
        String segmentCampaign = create(pushDefinition("order_without_review", campaign("{\"segmentId\":\"" + UUID.randomUUID() + "\"}")));
        call(post(AUTO + "/" + segmentCampaign + "/publish"), 409);
        // An automation campaign can never be broadcast.
        call(post(CTL + "/campaigns/" + ok + "/push/dispatch"), 409);
        UUID both = campaign("{\"automation\":true,\"segmentId\":\"" + UUID.randomUUID() + "\"}");
        call(post(CTL + "/campaigns/" + both + "/push/dispatch"), 409);
    }

    @Test void everyAvailableTriggerEvaluatesAndOrderTriggersUseRealOrders() throws Exception {
        UUID ok = campaign("{\"automation\":true}");
        UUID offer = offer(true);
        String subject = user(true);
        jdbc.sql("""
                INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, idempotency_key, completed_at)
                SELECT gen_random_uuid(), o.id, o.partner_id, :s, now() - interval '40 days', 'x', '1', 'completed', :k, now() - interval '40 days'
                FROM service_offer o WHERE o.id = :o""").param("s", subject).param("k", subject).param("o", offer).update();
        String inactive = live("{\"trigger\":\"inactive_customer\",\"inactiveDays\":30,\"conditions\":{\"all\":[{\"field\":\"orders_completed\",\"op\":\"gte\",\"value\":1}]},"
                + "\"action\":{\"type\":\"push\",\"campaignId\":\"" + ok + "\"}}");
        assertThat(run(inactive).get("sent").asInt()).isEqualTo(1);
        String review = live("{\"trigger\":\"order_without_review\",\"maxAgeDays\":60,\"delayMinutes\":1440,\"conditions\":{\"all\":[]},"
                + "\"action\":{\"type\":\"push\",\"campaignId\":\"" + campaign("{\"automation\":true}") + "\"}}");
        assertThat(run(review).get("sent").asInt()).isEqualTo(1);

        for (JsonNode t : call(get(AUTO + "/triggers"), 200)) {
            if (!t.get("available").asBoolean()) {
                assertThat(t.get("unavailableReason").asText()).isNotBlank();
                continue;
            }
            String trigger = t.get("trigger").asText();
            String definition = "push".equals(t.get("actionType").asText()) ? pushDefinition(trigger, ok) : taskDefinition(trigger);
            if ("inactive_customer".equals(trigger)) definition = definition.replace("\"conditions\"", "\"inactiveDays\":30,\"conditions\"");
            send(post(AUTO + "/preview"), "{\"definition\":" + definition + "}", 200);
        }
    }

    @Test void businessScenariosOnlyCreateInternalTasks() throws Exception {
        UUID partner = partner();
        String id = live("{\"trigger\":\"business_without_services\",\"conditions\":{\"all\":[{\"field\":\"active_services\",\"op\":\"eq\",\"value\":0}]},"
                + "\"action\":{\"type\":\"task\",\"taskTitle\":\"Help to add services\"}}");
        assertThat(run(id).get("tasksCreated").asInt()).isGreaterThanOrEqualTo(1);
        assertThat(run(id).get("tasksCreated").asInt()).isZero();
        assertThat(SENT).isEmpty();
        String task = null;
        for (JsonNode t : call(get(AUTO + "/tasks"), 200)) {
            if (t.get("subjectId").asText().equals(partner.toString())) task = t.get("id").asText();
        }
        assertThat(task).isNotNull();
        assertThat(send(post(AUTO + "/tasks/" + task + "/close"), "{\"status\":\"done\"}", 200).get("status").asText()).isEqualTo("done");
        send(post(AUTO + "/tasks/" + task + "/close"), "{\"status\":\"done\"}", 409);
    }
}
