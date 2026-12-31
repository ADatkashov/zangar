package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.trust.infrastructure.CentralAuditRelay;
import io.micrometer.core.instrument.MeterRegistry;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;

/** Security events queued for the central audit and sent, with the channel switched on. Own database. */
@SpringBootTest
@AutoConfigureMockMvc
class CentralAuditForwardingTest extends IntegrationBase {
    private static final CentralAuditStub PLATFORM = new CentralAuditStub();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("central_audit");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
        r.add("zangar.fraud.evaluation-enabled", () -> "false");
        r.add("zangar.account-deletion.execute", () -> "true");
        r.add("zangar.account-deletion.sweep-initial-ms", () -> "3600000");
        r.add("zangar.account-deletion.grace-days", () -> "0");
        PLATFORM.configure(r);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired SecurityEvents events;
    @Autowired CentralAuditRelay relay;
    @Autowired MeterRegistry meters;
    @Autowired ApplicationContext context;
    @Autowired PlatformTransactionManager transactions;
    @MockitoBean IdentityAdminClient identities;

    @BeforeEach void clean() {
        jdbc.sql("DELETE FROM global_outbox").update();
        PLATFORM.received.clear();
        PLATFORM.refuse = false;
    }

    private long number(String sql) {
        return jdbc.sql(sql).query(Long.class).single();
    }

    private static SecurityEvents.Event event(SecurityEvents.Type type, String actor, String action) {
        return new SecurityEvents.Event(type, actor, action, "account", actor, null, null);
    }

    @Test void aRecordedEventIsSentOnceWithItsFields() {
        events.record(event(SecurityEvents.Type.SESSION_REVOKED, "sent-1", "account.session_revoke"));
        assertThat(number("SELECT count(*) FROM security_event WHERE actor_subject = 'sent-1'")).isOne();
        assertThat(relay.send()).isOne();
        assertThat(relay.send()).isZero();
        assertThat(PLATFORM.authorizations).containsOnly("Bearer stub-token");
        JsonNode sent = PLATFORM.ofType("trust.security_event.recorded");
        assertThat(sent.get("source").asString()).isEqualTo("home");
        JsonNode payload = sent.get("payload");
        assertThat(payload.get("shard").asString()).isEmpty();
        assertThat(payload.get("actor").asString()).isEqualTo("sent-1");
        assertThat(payload.get("actorRole").asString()).isEqualTo("system");
        assertThat(payload.get("type").asString()).isEqualTo("session_revoked");
        assertThat(payload.get("result").asString()).isEqualTo("SUCCESS");
        assertThat(payload.get("severity").asString()).isEqualTo("INFO");
        // A delivered row keeps no payload.
        assertThat(jdbc.sql("SELECT payload::text FROM global_outbox").query(String.class).list()).containsOnly("{}");
    }

    @Test void theQueueFollowsTheBusinessTransactionAndTheLocalCount() {
        new TransactionTemplate(transactions).executeWithoutResult(tx -> {
            events.record(event(SecurityEvents.Type.SESSION_REVOKED, "rolled-back", "account.session_revoke"));
            tx.setRollbackOnly();
        });
        assertThat(number("SELECT count(*) FROM global_outbox")).isZero();
        for (int i = 0; i < 3; i++) {
            events.record(event(SecurityEvents.Type.ACCESS_DENIED, "flood", "GET /a;b%20<x>"));
        }
        assertThat(number("SELECT count(*) FROM security_event WHERE actor_subject = 'flood'"))
                .isEqualTo(number("SELECT count(*) FROM global_outbox"));
        relay.send();
        assertThat(PLATFORM.received.getFirst().get("payload").get("action").asString()).isEqualTo("GET /a_b_20_x_");
    }

    @Test void aFailingQueueKeepsTheLocalRecord() {
        double before = meters.counter("zangar.trust.forward.failed").count();
        jdbc.sql("ALTER TABLE global_outbox RENAME TO global_outbox_away").update();
        try {
            events.record(event(SecurityEvents.Type.SESSION_REVOKED, "kept", "account.session_revoke"));
        } finally {
            jdbc.sql("ALTER TABLE global_outbox_away RENAME TO global_outbox").update();
        }
        assertThat(number("SELECT count(*) FROM security_event WHERE actor_subject = 'kept'")).isOne();
        assertThat(meters.counter("zangar.trust.forward.failed").count()).isEqualTo(before + 1);
    }

    @Test void anExecutedAccountDeletionIsAnnouncedAndRefusedEventsForgetTheSubject() throws Exception {
        String subject = "erased-" + BookingApiTest.uid();
        PLATFORM.refuse = true;
        mvc.perform(post("/api/v1/me/account-deletion").with(BookingApiTest.as(subject, "consumer"))
                .contentType("application/json").content("{\"confirm\":true}")).andExpect(status().isOk());
        relay.send();
        assertThat(number("SELECT count(*) FROM global_outbox WHERE dead_at IS NOT NULL")).isOne();

        PLATFORM.refuse = false;
        PLATFORM.received.clear();
        ReflectionTestUtils.invokeMethod(context.getBean("accountDeletionSweeper"), "sweep");
        assertThat(jdbc.sql("SELECT status FROM account_deletion_request WHERE subject = :s").param("s", subject)
                .query(String.class).single()).isEqualTo("completed");
        // The dead letter is kept for a requeue, without the subject.
        List<String> dead = jdbc.sql("SELECT payload::text FROM global_outbox WHERE dead_at IS NOT NULL")
                .query(String.class).list();
        assertThat(dead).singleElement().asString().contains("erased:local").doesNotContain(subject);
        assertThat(relay.send()).isOne();
        assertThat(PLATFORM.ofType("trust.subject.erased").get("payload").get("subject").asString()).isEqualTo(subject);
    }

    /** The channel alone copies no personal data: each part has its own switch. */
    @Test void withoutTheIdentitySwitchNothingAboutPeopleIsQueued() throws Exception {
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put("/api/v1/me/profile")
                .with(BookingApiTest.as("quiet-1", "consumer")).contentType("application/json")
                .content("{\"displayName\":\"A\"}")).andExpect(status().isOk());
        assertThat(number("SELECT count(*) FROM global_outbox WHERE event_type NOT LIKE 'trust.%'")).isZero();
        assertThat(context.getBeanNamesForType(com.zangar.homeservices.globalsync.application.ErasureWorker.class))
                .isEmpty();
    }
}
