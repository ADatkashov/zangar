package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.hub.Inbox;
import com.zangar.globaldata.http.ClientCredentialsToken;
import com.zangar.globaldata.http.HttpPlatform;
import com.zangar.globaldata.producer.Outbox;
import com.zangar.globaldata.producer.OutboxRelay;
import com.zangar.platformcore.trust.application.AuditRetention;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.ObjectNode;

/** The central audit: from a domain outbox over HTTP, as the least-privilege role, to the Control API. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@Timeout(120)
class TrustAuditTest {
    private static final String EVENT = "trust.security_event.recorded";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry registry) {
        registry.add("DB_URL", () -> Environment.url("platform_db"));
        registry.add("DB_USER", () -> "platform_core_app");
        registry.add("DB_PASSWORD", () -> Environment.PASSWORD);
        registry.add("OIDC_ISSUER", () -> Environment.ISSUER);
        registry.add("OIDC_JWK_SET_URI", () -> Environment.identity("/jwks").toString());
        registry.add("ZANGAR_CORE_CLIENTS", () -> "svc-home=home,svc-beauty=beauty,svc-other=other");
        registry.add("ZANGAR_CORE_TRUST_ENABLED", () -> "true");
        registry.add("ZANGAR_CORE_TRUST_READERS", () -> "subject-reader");
        registry.add("ZANGAR_CORE_TRUST_RETENTION_DAYS", () -> "30");
    }

    @LocalServerPort
    int port;

    @Autowired
    Inbox inbox;

    @Autowired
    AuditRetention retention;

    private static final org.postgresql.ds.PGSimpleDataSource domainSource =
            Environment.source("domain_db", Environment.POSTGRES.getUsername());
    private final JdbcTemplate domain = new JdbcTemplate(domainSource);
    private final TransactionTemplate domainTx =
            new TransactionTemplate(new DataSourceTransactionManager(domainSource));
    private final Outbox outbox = new Outbox("home", domainSource);
    private final JdbcTemplate platform =
            new JdbcTemplate(Environment.source("platform_db", Environment.POSTGRES.getUsername()));
    private final JdbcTemplate runtime =
            new JdbcTemplate(Environment.source("platform_db", "platform_core_app"));

    @BeforeEach
    void clean() {
        domain.execute("TRUNCATE global_outbox");
        platform.execute("ALTER TABLE core.trust_audit_event DISABLE TRIGGER USER");
        platform.execute("ALTER TABLE core.trust_erased_subject DISABLE TRIGGER USER");
        platform.execute("TRUNCATE core.trust_audit_event, core.trust_erased_subject, core.global_inbox");
        platform.execute("ALTER TABLE core.trust_audit_event ENABLE TRIGGER USER");
        platform.execute("ALTER TABLE core.trust_erased_subject ENABLE TRIGGER USER");
    }

    private static ObjectNode payload(String shard, String actor) {
        return Json.MAPPER.createObjectNode().put("shard", shard).put("type", "session_revoked").put("actor", actor)
                .put("actorRole", "consumer").put("action", "DELETE /api/v1/me/security/sessions/{sessionId}")
                .put("resourceType", "account").put("resourceId", actor).put("result", "SUCCESS")
                .put("severity", "INFO").put("correlationId", "0f8fad5b-d9cb-469f-a165-70867728950e");
    }

    private Envelope append(String id, ObjectNode body) {
        return domainTx.execute(tx -> outbox.appendFact(Outbox.Change.of(EVENT, "security_event", id, body)));
    }

    private Envelope erasure(String subject) {
        return domainTx.execute(tx -> outbox.appendFact(Outbox.Change.of("trust.subject.erased", "subject",
                UUID.randomUUID().toString(), Json.MAPPER.createObjectNode().put("subject", subject))));
    }

    private HttpPlatform as(String client) {
        return new HttpPlatform(base(), client.equals("svc-home")
                ? new ClientCredentialsToken(Environment.identity("/token"), client, "test-only", Duration.ofSeconds(5))
                : () -> Environment.serviceToken(client), Duration.ofSeconds(20));
    }

    private int drain() {
        return new OutboxRelay(domainSource, as("svc-home"), OutboxRelay.Settings.defaults(),
                new SimpleMeterRegistry()).drain();
    }

    private URI base() {
        return URI.create("http://127.0.0.1:" + port);
    }

    private List<String> actors() {
        return platform.queryForList("SELECT actor_subject FROM core.trust_audit_event ORDER BY source_event_id",
                String.class);
    }

    private long count(String where) {
        return platform.queryForObject("SELECT count(*) FROM core.trust_audit_event WHERE " + where, Long.class);
    }

    @Test
    void eventsOfEveryDomainAndShardArriveOnce() throws Exception {
        Envelope first = append("home-1:1", payload("home-1", "alice"));
        append("home-2:1", payload("home-2", "alice"));
        assertThat(drain()).isEqualTo(2);
        // The same envelope again, then the same journal row appended again.
        assertThat(as("svc-home").send(List.of(first))).extracting(Delivery.Result::status)
                .containsExactly(Delivery.Status.DUPLICATE);
        append("home-1:1", payload("home-1", "alice"));
        assertThat(drain()).isEqualTo(1);
        Envelope beauty = new Envelope(UUID.randomUUID(), "beauty", EVENT, 1, "security_event", "home-1:1", 1,
                Instant.now(), null, false, payload("", "bob"));
        assertThat(as("svc-beauty").send(List.of(beauty))).extracting(Delivery.Result::status)
                .containsExactly(Delivery.Status.APPLIED);
        assertThat(platform.queryForList("SELECT source_domain || '/' || source_shard FROM core.trust_audit_event "
                + "ORDER BY 1", String.class)).containsExactly("beauty/", "home/home-1", "home/home-2");
    }

    @Test
    void onlyTheExpectedShapeIsKept() throws Exception {
        ObjectNode noisy = payload("", "alice").put("phone", "+7 701 000 00 00").put("resourceId", "a@example.org")
                .put("correlationId", "call me on 87010000000");
        append("1", noisy);
        assertThat(drain()).isEqualTo(1);
        assertThat(platform.queryForList("SELECT row_to_json(e)::text FROM core.trust_audit_event e", String.class))
                .singleElement().asString().doesNotContain("+7 701", "87010000000", "example.org", "phone");
        assertThat(count("resource_id IS NULL AND correlation_id IS NULL")).isOne();

        for (ObjectNode bad : List.of(payload("", "a@example.org"), payload("", "alice").put("severity", "FATAL"),
                payload("", "alice").put("action", "<script>"), payload("Bad Shard", "alice"))) {
            assertThat(as("svc-home").send(List.of(append(UUID.randomUUID().toString(), bad))))
                    .extracting(Delivery.Result::code).containsExactly("invalid_payload");
        }
        // A domain that is not a source of the type.
        Envelope other = new Envelope(UUID.randomUUID(), "other", EVENT, 1, "security_event", "1", 1, Instant.now(),
                null, false, payload("", "alice"));
        assertThat(as("svc-other").send(List.of(other))).extracting(Delivery.Result::code)
                .containsExactly("source_not_allowed");
        assertThat(count("true")).isOne();
    }

    @Test
    void anErasedAccountIsPseudonymisedWhicheverArrivesFirst() throws Exception {
        append("1", payload("", "alice"));
        ObjectNode aboutHer = payload("", "admin").put("resourceType", "operator").put("resourceId", "alice");
        append("2", aboutHer);
        append("3", payload("", "bob"));
        drain();
        erasure("alice");
        drain();
        // Arrives after the erasure, as from a shard that was behind.
        append("4", payload("", "alice"));
        erasure("alice");
        assertThat(drain()).isEqualTo(2);

        assertThat(count("actor_subject = 'alice' OR resource_id = 'alice'")).isZero();
        String pseudonym = platform.queryForObject("SELECT pseudonym FROM core.trust_erased_subject", String.class);
        assertThat(pseudonym).startsWith("erased:").doesNotContain("alice");
        assertThat(actors()).containsExactly(pseudonym, "admin", "bob", pseudonym);
        assertThat(platform.queryForList("SELECT resource_id FROM core.trust_audit_event WHERE source_event_id = '2'",
                String.class)).containsExactly(pseudonym);
        assertThat(domain.queryForList("SELECT payload::text FROM global_outbox", String.class)).containsOnly("{}");
    }

    @Test
    void erasureAndArrivalsInParallelLeaveNoSubject() throws Exception {
        List<Envelope> events = new ArrayList<>();
        for (int i = 0; i < 40; i++) {
            events.add(append("p" + i, payload("", "carol")));
        }
        events.add(20, erasure("carol"));
        try (var pool = Executors.newFixedThreadPool(5)) {
            List<Future<Delivery.Result>> results = new ArrayList<>();
            for (Envelope event : events) {
                results.add(pool.submit(() -> inbox.receive("home", event)));
            }
            for (Future<Delivery.Result> result : results) {
                assertThat(result.get().status()).isEqualTo(Delivery.Status.APPLIED);
            }
        }
        assertThat(count("true")).isEqualTo(40);
        assertThat(count("actor_subject = 'carol' OR resource_id = 'carol'")).isZero();
    }

    @Test
    void theAuditCannotBeRewritten() throws Exception {
        append("1", payload("", "alice"));
        drain();
        for (String sql : List.of("UPDATE core.trust_audit_event SET severity = 'HIGH'",
                "UPDATE core.trust_audit_event SET actor_subject = 'mallory'",
                "DELETE FROM core.trust_audit_event", "TRUNCATE core.trust_audit_event",
                "DELETE FROM core.trust_erased_subject", "TRUNCATE core.trust_erased_subject")) {
            assertThatThrownBy(() -> runtime.execute(sql)).as(sql).isInstanceOf(DataAccessException.class);
        }
        // Not even the schema owner removes a young record.
        assertThatThrownBy(() -> platform.execute("DELETE FROM core.trust_audit_event"))
                .isInstanceOf(DataAccessException.class);
        assertThat(count("actor_subject = 'alice' AND severity = 'INFO'")).isOne();
    }

    @Test
    void retentionRemovesOnlyExpiredRecords() throws Exception {
        append("1", payload("", "alice"));
        drain();
        platform.update("INSERT INTO core.trust_audit_event (source_domain, source_shard, source_event_id, type, "
                + "occurred_at, recorded_at, actor_subject, actor_role, action, result, severity) VALUES ('home', '', "
                + "'old', 'session_revoked', now() - interval '41 days', now() - interval '31 days', 'alice', "
                + "'consumer', 'a', 'SUCCESS', 'INFO')");
        assertThat(retention.purge()).isEqualTo(1);
        assertThat(platform.queryForList("SELECT source_event_id FROM core.trust_audit_event", String.class))
                .containsExactly("1");
    }

    private HttpResponse<String> get(String path, String token) throws Exception {
        HttpRequest.Builder request = HttpRequest.newBuilder(base().resolve("/api/v1/control/security/audit" + path));
        if (token != null) {
            request.header("Authorization", "Bearer " + token);
        }
        return HttpClient.newHttpClient().send(request.build(), HttpResponse.BodyHandlers.ofString());
    }

    private static String control(String client, String... roles) {
        return Environment.controlToken(client, List.of(roles));
    }

    private JsonNode read(String path) throws Exception {
        HttpResponse<String> response = get(path, control("reader", "control"));
        assertThat(response.statusCode()).as(path).isEqualTo(200);
        return Json.MAPPER.readTree(response.body());
    }

    @Test
    void onlyAListedControlOperatorReads() throws Exception {
        for (String path : List.of("/events", "/summary")) {
            assertThat(get(path, null).statusCode()).isEqualTo(401);
            assertThat(get(path, Environment.token("zangar-api", "reader", List.of("control"))).statusCode())
                    .isEqualTo(403);
            assertThat(get(path, Environment.serviceToken("reader")).statusCode()).isEqualTo(401);
            assertThat(get(path, control("reader")).statusCode()).isEqualTo(403);
            assertThat(get(path, control("stranger", "control")).statusCode()).isEqualTo(403);
            assertThat(get(path, control("reader", "control")).statusCode()).isEqualTo(200);
        }
    }

    @Test
    void theReadApiFiltersPagesAndCounts() throws Exception {
        for (int i = 1; i <= 3; i++) {
            append("s:" + i, payload("home-1", "alice"));
            Thread.sleep(2);
        }
        append("s:4", payload("home-2", "bob").put("type", "access_denied").put("result", "DENIED")
                .put("severity", "MEDIUM"));
        drain();
        JsonNode first = read("/events?limit=3");
        assertThat(first.get("items").size()).isEqualTo(3);
        assertThat(first.get("items").get(0).get("actor").asString()).isEqualTo("bob");
        assertThat(first.get("items").get(0).get("shard").asString()).isEqualTo("home-2");
        JsonNode second = read("/events?limit=3&beforeId=" + first.get("next").asLong());
        assertThat(second.get("items").size()).isOne();
        assertThat(second.get("next").isNull()).isTrue();
        assertThat(second.get("items").get(0).get("sourceEventId").asString()).isEqualTo("s:1");
        assertThat(read("/events?actor=alice&domain=home&shard=home-1").get("items").size()).isEqualTo(3);
        assertThat(read("/events?type=access_denied&result=DENIED&severity=MEDIUM").get("items").size()).isOne();
        assertThat(read("/events?from=2999-01-01T00:00:00Z").get("items").size()).isZero();
        assertThat(read("/events?actor=%27%20OR%20true--").get("items").size()).isZero();
        JsonNode totals = read("/summary?shard=home-1").get("totals");
        assertThat(totals.size()).isOne();
        assertThat(totals.get(0).get("count").asLong()).isEqualTo(3);
        for (String bad : List.of("/events?limit=0", "/events?limit=101", "/events?from=yesterday",
                "/events?cityId=x", "/summary?beforeId=x")) {
            assertThat(get(bad, control("reader", "control")).statusCode()).as(bad).isEqualTo(400);
        }
    }
}
