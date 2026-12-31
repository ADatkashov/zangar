package com.zangar.homeservices;

import com.zangar.homeservices.account.domain.PersonalDataErasure;
import com.zangar.homeservices.operators.domain.OperatorRole;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.application.FraudEvaluation;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Security events, company member removal, incidents and the monitor-only rule engine. Own database: it counts rows. */
@SpringBootTest
@AutoConfigureMockMvc
class SecurityTrustApiTest extends IntegrationBase {
    private static final String BASE = "/api/v1/control/security";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("security_trust");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
        r.add("zangar.fraud.evaluation-enabled", () -> "false");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired SecurityEvents events;
    @Autowired FraudEvaluation evaluation;
    @Autowired PlatformTransactionManager transactions;
    @Autowired @Qualifier("fraudErasure") PersonalDataErasure erasure;

    private long number(String sql) {
        return jdbc.sql(sql).query(Long.class).single();
    }

    private JsonNode control(MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        request.with(BookingApiTest.control());
        if (body != null) request.contentType("application/json").content(body);
        MvcResult r = mvc.perform(request).andExpect(status().is(expected)).andReturn();
        return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString());
    }

    private String company(String owner) throws Exception {
        control(post("/api/v1/control/partners"), "{\"name\":\"P " + owner + "\",\"memberSubject\":\"" + owner + "\"}", 201);
        return jdbc.sql("SELECT partner_id::text FROM partner_member WHERE subject = :s").param("s", owner).query(String.class).single();
    }

    private void member(String subject, String partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, CAST(:p AS uuid), :r)")
                .param("s", subject).param("p", partner).param("r", role).update();
    }

    private int remove(String caller, String target) throws Exception {
        return mvc.perform(delete("/api/v1/partner/members/" + target).with(BookingApiTest.as(caller, "business")))
                .andReturn().getResponse().getStatus();
    }

    @Test void theCentralAuditIsOffUnlessConfigured() {
        events.record(new SecurityEvents.Event(SecurityEvents.Type.SESSION_REVOKED, "local-only", "account.session_revoke",
                "account", "local-only", null, null));
        assertThat(number("SELECT count(*) FROM security_event WHERE actor_subject = 'local-only'")).isOne();
        assertThat(number("SELECT count(*) FROM global_outbox")).isZero();
    }

    @Test void rolesAreListedAsEnforced() throws Exception {
        JsonNode roles = control(get(BASE + "/roles"), null, 200);
        assertThat(roles.size()).isEqualTo(OperatorRole.values().length);
        for (JsonNode role : roles) {
            var expected = OperatorRole.fromCode(role.get("role").asString()).orElseThrow().permissions().stream().map(Enum::name);
            assertThat(role.get("permissions").valueStream().map(JsonNode::asString)).containsExactlyElementsOf(expected.toList());
        }
    }

    @Test void deletionRequestsAreListedPendingFirstAndNothingIsExecuted() throws Exception {
        String u = BookingApiTest.uid();
        String insert = "INSERT INTO account_deletion_request(subject, status, requested_at, scheduled_for, cancelled_at) VALUES ";
        jdbc.sql(insert + "('late-" + u + "', 'pending', now() - interval '40 days', now() - interval '10 days', NULL), "
                + "('soon-" + u + "', 'pending', now(), now() + interval '30 days', NULL), "
                + "('gone-" + u + "', 'cancelled', now() - interval '50 days', now() - interval '20 days', now())").update();
        JsonNode all = control(get(BASE + "/deletion-requests"), null, 200);
        assertThat(all.get("executionEnabled").asBoolean()).isFalse();
        assertThat(all.get("total").asLong()).isEqualTo(3);
        assertThat(all.get("items").valueStream().map(i -> i.get("subject").asString()))
                .containsExactly("late-" + u, "soon-" + u, "gone-" + u);
        JsonNode second = control(get(BASE + "/deletion-requests?status=pending&limit=1&offset=1"), null, 200);
        assertThat(second.get("total").asLong()).isEqualTo(2);
        assertThat(second.get("items").get(0).get("subject").asString()).isEqualTo("soon-" + u);
        assertThat(control(get(BASE + "/deletion-requests?status=done"), null, 422).get("code").asString())
                .isEqualTo("invalid_deletion_query");
        control(get(BASE + "/deletion-requests?limit=101"), null, 422);
        assertThat(number("SELECT count(*) FROM account_deletion_request WHERE status = 'pending'")).isEqualTo(2);
    }

    @Test void memberRemovalFollowsTheRoleMatrixAndEndsAccess() throws Exception {
        String u = BookingApiTest.uid();
        String partner = company("own-" + u);
        company("other-" + u);
        jdbc.sql("UPDATE partner SET city = 'almaty' WHERE id = CAST(:p AS uuid)").param("p", partner).update();
        for (String role : new String[] {"OWNER", "MANAGER", "STAFF", "VIEWER"}) member(role + "-" + u, partner, role);

        for (String role : new String[] {"MANAGER", "STAFF", "VIEWER"}) {
            mvc.perform(delete("/api/v1/partner/members/own-" + u).with(BookingApiTest.as(role + "-" + u, "business")))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        }
        mvc.perform(delete("/api/v1/partner/members/VIEWER-" + u).with(BookingApiTest.as("other-" + u, "business")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("member_not_found"));
        assertThat(remove("nobody-" + u, "VIEWER-" + u)).isEqualTo(403);
        assertThat(mvc.perform(delete("/api/v1/partner/members/x").with(BookingApiTest.as("own-" + u, "consumer")))
                .andReturn().getResponse().getStatus()).isEqualTo(403);
        mvc.perform(delete("/api/v1/partner/members/own-" + u).with(BookingApiTest.as("own-" + u, "business")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("self_removal_forbidden"));

        for (String role : new String[] {"MANAGER", "STAFF", "VIEWER", "OWNER"}) {
            assertThat(remove("own-" + u, role + "-" + u)).isEqualTo(204);
            mvc.perform(get("/api/v1/partner/access").with(BookingApiTest.as(role + "-" + u, "business")))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        }
        assertThat(remove("own-" + u, "MANAGER-" + u)).isEqualTo(404);
        assertThat(number("SELECT count(*) FROM partner_member_audit WHERE action = 'MEMBER_REMOVED' AND actor = 'own-" + u + "'")).isEqualTo(4);
        assertThat(number("SELECT count(*) FROM security_event WHERE type = 'company_member_removed' AND actor_role = 'business' "
                + "AND city_id IS NOT NULL AND actor_subject = 'own-" + u + "'")).isEqualTo(4);
        // the refused calls above were recorded as denials, one per actor and minute
        assertThat(number("SELECT count(*) FROM security_event WHERE type = 'access_denied' AND actor_subject = 'STAFF-" + u + "'")).isPositive();
    }

    private void invite(String partner, String by, String role) {
        jdbc.sql("INSERT INTO partner_member_invite(id, partner_id, phone, role, invited_by, expires_at) "
                        + "VALUES (gen_random_uuid(), CAST(:p AS uuid), :ph, :r, :by, now() + interval '1 day')")
                .param("p", partner).param("ph", "+7701" + String.format("%07d", Math.floorMod((by + role).hashCode(), 10_000_000)))
                .param("r", role).param("by", by).update();
    }

    private long pendingBy(String subject) {
        return number("SELECT count(*) FROM partner_member_invite WHERE invited_by = '" + subject + "' AND revoked_at IS NULL");
    }

    @Test void losingARoleRevokesTheInvitationsItAllowed() throws Exception {
        String u = BookingApiTest.uid();
        String partner = company("own-" + u);
        member("co-" + u, partner, "OWNER");
        member("mgr-" + u, partner, "MANAGER");
        invite(partner, "co-" + u, "MANAGER");
        invite(partner, "mgr-" + u, "STAFF");
        invite(partner, "mgr-" + u, "MANAGER");

        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/partner/members/co-" + u + "/role")
                .with(BookingApiTest.as("own-" + u, "business")).contentType("application/json").content("{\"role\":\"MANAGER\"}")).andExpect(status().isOk());
        assertThat(pendingBy("co-" + u)).as("a manager cannot invite managers").isZero();
        assertThat(remove("own-" + u, "mgr-" + u)).isEqualTo(204);
        assertThat(pendingBy("mgr-" + u)).isZero();
    }

    @Test void repeatableEventsAreBounded() {
        String actor = "bounded-" + BookingApiTest.uid();
        for (int i = 0; i < 3; i++) {
            events.record(new SecurityEvents.Event(SecurityEvents.Type.ACCOUNT_DELETION_REQUESTED, actor,
                    "account.deletion_request", "account", actor, null, null));
        }
        assertThat(number("SELECT count(*) FROM security_event WHERE actor_subject = '" + actor + "'")).isBetween(1L, 2L);
    }

    @Test void theSeriesUsesBusinessDaysJustAfterMidnight() throws Exception {
        jdbc.sql("INSERT INTO security_event (type, occurred_at, actor_subject, actor_role, action, result, severity) "
                + "VALUES ('session_revoked', date_trunc('day', now() AT TIME ZONE 'Asia/Almaty') AT TIME ZONE 'Asia/Almaty', "
                + "'midnight', 'system', 'test', 'SUCCESS', 'INFO')").update();
        JsonNode summary = control(get(BASE + "/summary?days=7"), null, 200);
        long total = 0;
        for (JsonNode day : summary.get("series")) total += day.get("count").asLong();
        assertThat(total).isEqualTo(summary.get("totalEvents").asLong());
        assertThat(summary.get("series").get(6).get("count").asLong()).isPositive();
    }

    @Test void theDatabaseKeepsAnOwnerWhenTwoOwnersRemoveEachOtherAtOnce() throws Exception {
        for (int round = 0; round < 5; round++) {
            String u = BookingApiTest.uid();
            String partner = company("a-" + u);
            member("b-" + u, partner, "OWNER");
            var start = new CountDownLatch(1);
            var bothDeleted = new CountDownLatch(2);
            try (var pool = Executors.newFixedThreadPool(2)) {
                List<Callable<Boolean>> calls = List.of("a-" + u, "b-" + u).stream().<Callable<Boolean>>map(s -> () -> {
                    start.await();
                    try {
                        new TransactionTemplate(transactions).executeWithoutResult(tx -> {
                            jdbc.sql("DELETE FROM partner_member WHERE subject = :s").param("s", s).update();
                            bothDeleted.countDown();
                            try {
                                bothDeleted.await(300, java.util.concurrent.TimeUnit.MILLISECONDS);
                            } catch (InterruptedException e) {
                                throw new IllegalStateException(e);
                            }
                        });
                        return true;
                    } catch (org.springframework.dao.DataIntegrityViolationException e) {
                        return false;
                    }
                }).toList();
                var futures = calls.stream().map(pool::submit).toList();
                start.countDown();
                assertThat(List.of(futures.get(0).get(), futures.get(1).get())).containsExactlyInAnyOrder(true, false);
            }
            assertThat(number("SELECT count(*) FROM partner_member WHERE partner_id = '" + partner + "' AND role = 'OWNER'")).isOne();
        }
    }

    @Test void eventsAreAppendOnlyBoundedAndNeverBreakTheCaller() {
        var denied = new SecurityEvents.Event(SecurityEvents.Type.ACCESS_DENIED, "flood", "GET /x", null, null, "forbidden", null);
        for (int i = 0; i < 20; i++) events.record(denied);
        assertThat(number("SELECT count(*) FROM security_event WHERE actor_subject = 'flood'")).isBetween(1L, 2L);
        for (String sql : new String[] {"UPDATE security_event SET severity = 'INFO'", "DELETE FROM security_event", "TRUNCATE security_event",
                "DELETE FROM risk_rule", "UPDATE risk_rule SET threshold = 2"}) {
            assertThatThrownBy(() -> jdbc.sql(sql).update()).hasMessageContaining("append-only");
        }
        // an event the database refuses is dropped; the caller's transaction still commits
        new TransactionTemplate(transactions).executeWithoutResult(tx -> {
            jdbc.sql("CREATE TABLE IF NOT EXISTS probe (n int)").update();
            events.record(new SecurityEvents.Event(SecurityEvents.Type.SESSION_REVOKED, "x".repeat(200), "a", null, null, null, null));
            jdbc.sql("INSERT INTO probe VALUES (1)").update();
        });
        assertThat(number("SELECT count(*) FROM probe")).isOne();
        // a rolled-back action leaves no event
        new TransactionTemplate(transactions).executeWithoutResult(tx -> {
            events.record(new SecurityEvents.Event(SecurityEvents.Type.SESSION_REVOKED, "rolled-back", "a", null, null, null, null));
            tx.setRollbackOnly();
        });
        assertThat(number("SELECT count(*) FROM security_event WHERE actor_subject = 'rolled-back'")).isZero();
    }

    @Test void incidentLifecycleWithTimelineAndOptimisticConcurrency() throws Exception {
        control(post(BASE + "/incidents"), "{\"title\":\"t\",\"category\":\"NOPE\",\"severity\":\"P1\",\"reason\":\"r\"}", 400);
        control(post(BASE + "/incidents"), "{\"title\":\"t\",\"category\":\"DATA\",\"severity\":\"P1\",\"reason\":\" \"}", 400);
        String id = control(post(BASE + "/incidents"), "{\"title\":\"Leak\",\"category\":\"DATA\",\"severity\":\"P1\",\"reason\":\"report\"}", 201)
                .get("incident").get("id").asString();
        String one = BASE + "/incidents/" + id;
        assertThat(control(post(one + "/status"), change("status", "CONTAINED", 1), 409).get("code").asString()).isEqualTo("invalid_transition");
        control(put(one + "/assignment"), "{\"assignee\":\"stranger\",\"reason\":\"r\",\"version\":1}", 422);
        control(put(one + "/assignment"), "{\"assignee\":\"ctl\",\"reason\":\"mine\",\"version\":1}", 200);
        assertThat(control(put(one + "/severity"), change("severity", "P0", 1), 409).get("code").asString()).isEqualTo("version_conflict");
        control(put(one + "/severity"), change("severity", "P0", 2), 200);
        int version = 3;
        for (String next : new String[] {"TRIAGED", "CONTAINED", "RESOLVED", "OPEN", "TRIAGED", "CONTAINED", "RESOLVED", "CLOSED"}) {
            control(post(one + "/status"), change("status", next, version++), 200);
        }
        assertThat(control(put(one + "/severity"), change("severity", "P3", version), 409).get("code").asString()).isEqualTo("incident_closed");
        JsonNode detail = control(get(one), null, 200);
        assertThat(detail.get("timeline").size()).isEqualTo(11);
        assertThat(detail.get("incident").get("status").asString()).isEqualTo("CLOSED");
        assertThat(control(get(BASE + "/incidents?status=CLOSED&severity=P0"), null, 200).get("total").asInt()).isEqualTo(1);
        control(get(BASE + "/incidents/" + UUID.randomUUID()), null, 404);
        assertThat(number("SELECT count(*) FROM control_audit_log WHERE target_type = 'incident' AND target_id = '" + id + "'")).isEqualTo(11);
    }

    private static String change(String field, String value, int version) {
        return "{\"" + field + "\":\"" + value + "\",\"reason\":\"because\",\"version\":" + version + "}";
    }

    private void denials(String actor, int minutes) {
        for (int i = 0; i < minutes; i++) {
            jdbc.sql("""
                    INSERT INTO security_event (type, actor_subject, actor_role, action, result, severity)
                    VALUES ('access_denied', :a, 'consumer', 'GET /x', 'DENIED', 'MEDIUM')""").param("a", actor).update();
        }
    }

    private String rule(String mode, int threshold, int version) {
        return "{\"mode\":\"" + mode + "\",\"threshold\":" + threshold + ",\"windowMinutes\":60,\"reason\":\"tune\",\"version\":" + version + "}";
    }

    @Test void rulesSignalOnlyUntilAHumanReviewIsAskedFor() throws Exception {
        assertThat(control(get(BASE + "/rules"), null, 200).size()).isEqualTo(4);
        assertThat(number("SELECT count(*) FROM risk_rule WHERE version = 1 AND mode <> 'MONITOR_ONLY'")).isZero();
        String key = BASE + "/rules/repeated_access_denied";
        control(put(key), rule("ENFORCE", 3, 1), 400);
        control(put(key), rule("MONITOR_ONLY", 1, 1), 400);
        control(put(BASE + "/rules/unknown"), rule("MONITOR_ONLY", 3, 1), 404);
        String actor = "noisy-" + BookingApiTest.uid();
        denials(actor, 5);
        assertThat(evaluation.evaluate()).isPositive();
        assertThat(evaluation.evaluate()).isZero(); // one signal per window
        assertThat(number("SELECT count(*) FROM risk_signal WHERE subject_id = '" + actor + "' AND observed >= 5 AND threshold = 5")).isOne();
        assertThat(number("SELECT count(*) FROM fraud_case WHERE subject_id = '" + actor + "'")).isZero();

        control(put(key), rule("MANUAL_REVIEW", 3, 1), 200);
        control(put(key), rule("DISABLED", 3, 1), 409);
        evaluation.evaluate();
        evaluation.evaluate();
        JsonNode cases = control(get(BASE + "/fraud-cases?status=OPEN&rule=repeated_access_denied"), null, 200);
        String id = null;
        for (JsonNode item : cases.get("items")) {
            if (actor.equals(item.get("subjectId").asString())) id = item.get("id").asString();
        }
        assertThat(id).isNotNull();
        String decision = BASE + "/fraud-cases/" + id + "/decision";
        control(post(decision), "{\"decision\":\"BLOCK\",\"reason\":\"r\"}", 400);
        JsonNode decided = control(post(decision), "{\"decision\":\"FALSE_POSITIVE\",\"reason\":\"test traffic\"}", 200);
        assertThat(decided.get("history").size()).isEqualTo(2);
        assertThat(decided.get("signals").size()).isEqualTo(2);
        control(post(decision), "{\"decision\":\"CONFIRMED\",\"reason\":\"r\"}", 409);
        evaluation.evaluate();
        assertThat(number("SELECT count(*) FROM fraud_case WHERE subject_id = '" + actor + "'")).isOne();

        control(put(key), rule("DISABLED", 3, 2), 200);
        String quiet = "quiet-" + BookingApiTest.uid();
        denials(quiet, 5);
        evaluation.evaluate();
        assertThat(number("SELECT count(*) FROM risk_signal WHERE subject_id = '" + quiet + "'")).isZero();
        assertThat(control(get(key + "/history"), null, 200).size()).isEqualTo(3);
        assertThat(number("SELECT count(*) FROM control_audit_log WHERE action = 'risk.rule_changed'")).isEqualTo(2);
    }

    @Test void bookingAndCancellationRulesReadRealOrders() throws Exception {
        jdbc.sql("""
                INSERT INTO risk_rule (rule_key, version, mode, threshold, window_minutes, reason, changed_by)
                VALUES ('client_booking_burst', 1000, 'MONITOR_ONLY', 2, 60, 'test', 'test'),
                       ('client_cancellation_burst', 1000, 'MONITOR_ONLY', 2, 60, 'test', 'test')""").update();
        var booking = new BookingApiTest();
        booking.mvc = mvc;
        String business = booking.partner();
        UUID offer = booking.offer(business, "almaty", "Электрик");
        String client = "burst-" + BookingApiTest.uid();
        for (int hour : new int[] {9, 10}) {
            String id = booking.body(booking.book(client, UUID.randomUUID().toString(), offer, BookingApiTest.slot(3, hour), 201)).get("id").asString();
            mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(client, "consumer")))
                    .andExpect(status().isOk());
        }
        evaluation.evaluate();
        assertThat(jdbc.sql("SELECT rule_key FROM risk_signal WHERE subject_id = :s").param("s", client).query(String.class).list())
                .containsExactlyInAnyOrder("client_booking_burst", "client_cancellation_burst");
    }

    @Test void onlyTheBookingLimitCanRefuseAndOnlyANewOrderAndItIsErasedWithTheAccount() throws Exception {
        String key = BASE + "/rules/client_booking_burst";
        JsonNode current = control(get(key + "/history"), null, 200).get(0);
        assertThat(current.get("enforceable").asBoolean()).isTrue();
        control(put(BASE + "/rules/client_dispute_burst"), rule("ENFORCE", 3, 1), 400);
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO risk_rule (rule_key, version, mode, threshold, window_minutes, reason, changed_by) "
                + "VALUES ('client_dispute_burst', 9, 'ENFORCE', 3, 60, 'x', 'x')").update()).hasMessageContaining("risk_rule_mode_check");
        var booking = new BookingApiTest();
        booking.mvc = mvc;
        UUID offer = booking.offer(booking.partner(), "almaty", "Электрик");
        String client = "limited-" + BookingApiTest.uid();
        String first = UUID.randomUUID().toString();
        String order = booking.body(booking.book(client, first, offer, BookingApiTest.slot(7, 9), 201)).get("id").asString();
        booking.book(client, UUID.randomUUID().toString(), offer, BookingApiTest.slot(7, 10), 201);
        control(put(key), rule("ENFORCE", 2, current.get("version").asInt()), 200);
        // Orders the partner declined or let expire do not count against the customer.
        jdbc.sql("UPDATE booking_request SET status = 'declined' WHERE id = :i").param("i", UUID.fromString(order)).update();
        String replacement = booking.body(booking.book(client, UUID.randomUUID().toString(), offer, BookingApiTest.slot(7, 12), 201))
                .get("id").asString();
        jdbc.sql("UPDATE booking_request SET status = 'pending' WHERE id = :i").param("i", UUID.fromString(order)).update();
        jdbc.sql("UPDATE booking_request SET status = 'declined' WHERE id = :i").param("i", UUID.fromString(replacement)).update();

        JsonNode refused = booking.body(booking.book(client, UUID.randomUUID().toString(), offer, BookingApiTest.slot(7, 11), 429));
        assertThat(refused.get("code").asString()).isEqualTo("booking_limit_reached");
        booking.book(client, first, offer, BookingApiTest.slot(7, 9), 200); // a retry of a created order is not refused
        booking.book("other-" + BookingApiTest.uid(), UUID.randomUUID().toString(), offer, BookingApiTest.slot(7, 11), 201);
        mvc.perform(post("/api/v1/booking-requests/" + order + "/cancel").with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isOk()); // nothing else is refused
        assertThat(number("SELECT count(*) FROM security_event WHERE type = 'booking_refused_by_rule' AND actor_subject = '" + client + "'")).isOne();

        evaluation.evaluate();
        String mine = "' AND rule_key = 'client_booking_burst'";
        String id = jdbc.sql("SELECT id::text FROM fraud_case WHERE subject_id = '" + client + mine).query(String.class).single();
        JsonNode signal = control(get(BASE + "/fraud-cases/" + id), null, 200).get("signals").get(0);
        assertThat(signal.get("facts").size()).isEqualTo(2);
        assertThat(signal.get("facts").toString()).contains("order " + order);
        control(post(BASE + "/fraud-cases/" + id + "/decision"), "{\"decision\":\"CONFIRMED\",\"reason\":\"about the person\"}", 200);
        assertThat(number("SELECT count(*) FROM control_audit_log WHERE target_id = '" + id + "' AND reason IS NOT NULL")).isZero();

        control(put(key), rule("MONITOR_ONLY", 8, current.get("version").asInt() + 1), 200);
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM risk_signal WHERE subject_id = :s").param("s", client).update())
                .hasMessageContaining("append-only");
        jdbc.sql("INSERT INTO account_deletion_request(subject, status, requested_at, scheduled_for) "
                + "VALUES (:s, 'pending', now(), now())").param("s", client).update();
        new TransactionTemplate(transactions).executeWithoutResult(t -> erasure.erase(client));
        assertThat(number("SELECT (SELECT count(*) FROM risk_signal WHERE subject_id = '" + client + "') + (SELECT count(*) FROM fraud_case "
                + "WHERE subject_id = '" + client + "') + (SELECT count(*) FROM fraud_case_event WHERE case_id = '" + id + "')")).isZero();
        jdbc.sql("UPDATE account_deletion_request SET status = 'completed', completed_at = now() WHERE subject = :s").param("s", client).update();
        jdbc.sql("INSERT INTO risk_rule (rule_key, version, mode, threshold, window_minutes, reason, changed_by) "
                + "VALUES ('client_booking_burst', :v, 'MONITOR_ONLY', 2, 60, 'test', 'test')").param("v", current.get("version").asInt() + 3).update();
        evaluation.evaluate(); // the orders stay, but nothing new is recorded about a deleted account
        assertThat(number("SELECT count(*) FROM risk_signal WHERE subject_id = '" + client + "'")).isZero();
        jdbc.sql("DELETE FROM account_deletion_request WHERE subject = :s").param("s", client).update(); // shared database
    }

    @Test void summaryAndEventListCountWhatIsStored() throws Exception {
        String actor = "sum-" + BookingApiTest.uid();
        events.record(new SecurityEvents.Event(SecurityEvents.Type.SESSION_REVOKED, actor, "session.revoke", "account", actor, null, null));
        JsonNode summary = control(get(BASE + "/summary?days=7"), null, 200);
        assertThat(summary.get("series").size()).isEqualTo(7);
        assertThat(summary.get("series").get(6).get("count").asLong()).isPositive();
        assertThat(summary.get("totalEvents").asLong()).isEqualTo(number("SELECT count(*) FROM security_event"));
        control(get(BASE + "/summary?days=91"), null, 400);
        JsonNode page = control(get(BASE + "/events?actor=" + actor + "&type=session_revoked&sort=severity&order=asc"), null, 200);
        assertThat(page.get("total").asInt()).isEqualTo(1);
        assertThat(page.get("items").get(0).get("action").asString()).isEqualTo("session.revoke");
        control(get(BASE + "/events?sort=actor"), null, 400);
        control(get(BASE + "/events?from=yesterday"), null, 400);
        control(get(BASE + "/events?limit=101"), null, 400);
    }
}
