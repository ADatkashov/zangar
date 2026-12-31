package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.consumer.ProjectionHandler;
import com.zangar.globaldata.consumer.ProjectionSync;
import com.zangar.globaldata.http.ClientCredentialsToken;
import com.zangar.globaldata.http.HttpPlatform;
import com.zangar.globaldata.producer.Outbox;
import com.zangar.globaldata.producer.OutboxRelay;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import java.util.function.Supplier;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.transaction.support.TransactionTemplate;

/** Domain database, HTTP, platform-core as its least-privilege role, and back into the domain database. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@Timeout(120)
class PlatformLoopTest {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry registry) {
        registry.add("DB_URL", () -> Environment.url("platform_db"));
        registry.add("DB_USER", () -> "platform_core_app");
        registry.add("DB_PASSWORD", () -> Environment.PASSWORD);
        registry.add("OIDC_ISSUER", () -> Environment.ISSUER);
        registry.add("OIDC_JWK_SET_URI", () -> Environment.identity("/jwks").toString());
        registry.add("ZANGAR_CORE_CLIENTS", () -> "svc-home=home,svc-beauty=beauty,svc-other=other");
        registry.add("ZANGAR_CORE_REFERENCE_ENABLED", () -> "true");
    }

    @LocalServerPort
    int port;

    private final JdbcTemplate domain = new JdbcTemplate(domainSource);
    private static final org.postgresql.ds.PGSimpleDataSource domainSource =
            Environment.source("domain_db", Environment.POSTGRES.getUsername());
    private final TransactionTemplate domainTx =
            new TransactionTemplate(new DataSourceTransactionManager(domainSource));
    private final Outbox outbox = new Outbox("home", domainSource);
    private final SimpleMeterRegistry meters = new SimpleMeterRegistry();

    @BeforeEach
    void clean() {
        domain.execute("TRUNCATE item_copy, global_outbox, global_aggregate_version, global_projection, "
                + "global_cursor");
        Environment.admin("platform_db", "TRUNCATE core.reference_item, core.global_inbox, "
                + "core.global_source_version, core.global_state, core.global_stream");
    }

    private URI base() {
        return URI.create("http://127.0.0.1:" + port);
    }

    private HttpPlatform platform(Supplier<String> token) {
        return new HttpPlatform(base(), token, Duration.ofSeconds(10));
    }

    private HttpPlatform asHome() {
        return platform(new ClientCredentialsToken(Environment.identity("/token"), "svc-home", "unused",
                Duration.ofSeconds(5)));
    }

    private OutboxRelay relay(Delivery.Transport transport) {
        return new OutboxRelay(domainSource, transport,
                new OutboxRelay.Settings(50, 5, Duration.ZERO, Duration.ZERO, Duration.ofMinutes(1)), meters);
    }

    private ProjectionSync sync() {
        return new ProjectionSync(domainSource, asHome(), new ProjectionHandler() {
            @Override
            public String stream() {
                return "reference";
            }

            @Override
            public void upsert(Envelope state, JdbcTemplate jdbc) {
                jdbc.update("INSERT INTO item_copy VALUES (?, ?) ON CONFLICT (id) DO UPDATE SET label = "
                        + "excluded.label", state.aggregateId(), state.payload().get("label").asString());
            }

            @Override
            public void remove(String type, String id, JdbcTemplate jdbc) {
                jdbc.update("DELETE FROM item_copy WHERE id = ?", id);
            }
        }, 2, meters);
    }

    private Envelope write(String id, String label) {
        return domainTx.execute(tx -> outbox.append(Outbox.Change.of("reference.item.changed", "item", id,
                Json.MAPPER.createObjectNode().put("label", label))));
    }

    private List<String> copy() {
        return domain.queryForList("SELECT id || '=' || label FROM item_copy ORDER BY id", String.class);
    }

    @Test
    void aDomainChangeReachesThePlatformAndComesBackAsAProjection() throws Exception {
        write("1", "one");
        write("2", "two");
        write("3", "three");
        assertThat(relay(asHome()).drain()).isEqualTo(3);
        assertThat(sync().pull()).isEqualTo(3);
        assertThat(copy()).containsExactly("home:1=one", "home:2=two", "home:3=three");

        write("1", "renamed");
        domainTx.executeWithoutResult(tx -> outbox.append(
                Outbox.Change.tombstone("reference.item.changed", "item", "2")));
        assertThat(relay(asHome()).drain()).isEqualTo(2);
        assertThat(sync().pull()).isEqualTo(2);
        assertThat(copy()).containsExactly("home:1=renamed", "home:3=three");
    }

    @Test
    void duplicateAndOutOfOrderDeliveriesOverHttpChangeNothing() throws Exception {
        Envelope old = write("1", "old");
        Envelope latest = write("1", "latest");
        HttpPlatform home = asHome();
        assertThat(home.send(List.of(latest))).extracting(Delivery.Result::status)
                .containsExactly(Delivery.Status.APPLIED);
        assertThat(home.send(List.of(old, latest))).extracting(Delivery.Result::status)
                .containsExactly(Delivery.Status.STALE, Delivery.Status.DUPLICATE);
        sync().pull();
        assertThat(copy()).containsExactly("home:1=latest");
    }

    @Test
    void aLostResponseAndAnOutageEndInExactlyOneEffect() throws Exception {
        write("1", "one");
        assertThat(relay(events -> {
            asHome().send(events);
            throw new IOException("response lost");
        }).drain()).isZero();
        HttpPlatform down = new HttpPlatform(URI.create("http://127.0.0.1:9"), () -> "unused",
                Duration.ofSeconds(2));
        assertThat(relay(down).drain()).isZero();
        assertThat(relay(asHome()).drain()).isEqualTo(1);
        ChangeFeed.Page page = asHome().read("reference", 0, 10, false);
        assertThat(page.head()).isEqualTo(1);
        assertThat(page.changes()).hasSize(1);
    }

    @Test
    void theSnapshotEndpointRepairsADamagedProjection() throws Exception {
        for (String id : List.of("1", "2", "3")) {
            write(id, id);
        }
        relay(asHome()).drain();
        sync().pull();
        domain.update("DELETE FROM item_copy WHERE id = 'home:1'");
        domain.update("UPDATE item_copy SET label = 'corrupted'");
        sync().pull();
        assertThat(copy()).containsExactly("home:2=corrupted", "home:3=corrupted");
        sync().resync();
        sync().pull();
        assertThat(copy()).containsExactly("home:1=1", "home:2=2", "home:3=3");
    }

    @Test
    void aFailingEventDoesNotBlockTheRestOfItsBatch() throws Exception {
        Envelope bad = write("1", " ");
        Envelope good = write("2", "fine");
        assertThat(asHome().send(List.of(bad, good))).containsExactly(
                Delivery.Result.rejected(bad.eventId(), "invalid_payload", false),
                Delivery.Result.of(good.eventId(), Delivery.Status.APPLIED));
    }

    @Test
    void theSenderCannotSpeakForAnotherDomain() throws Exception {
        Envelope forged = new Envelope(UUID.randomUUID(), "beauty", "reference.item.changed", 1, "item", "1", 1,
                Instant.now(), null, false, Json.MAPPER.createObjectNode().put("label", "x"));
        assertThat(asHome().send(List.of(forged))).extracting(Delivery.Result::code)
                .containsExactly("source_mismatch");
    }

    @Test
    void onlyConfiguredServiceClientsReachTheChannel() throws Exception {
        String changes = "/internal/v1/streams/reference/changes";
        assertThat(status(changes, null)).isEqualTo(401);
        // A user token, even with the control audience, is not a service token.
        assertThat(status(changes, Environment.token("zangar-api", "svc-home", List.of()))).isEqualTo(401);
        assertThat(status(changes, Environment.serviceToken("zangar-client"))).isEqualTo(403);
        assertThat(status(changes, Environment.serviceToken("svc-home"))).isEqualTo(200);
        assertThat(status("/internal/v1/streams/reference/snapshot", Environment.serviceToken("svc-beauty")))
                .isEqualTo(200);
        // A known client that is not a reader, and a stream that does not exist, look the same.
        assertThat(status(changes, Environment.serviceToken("svc-other"))).isEqualTo(403);
        assertThat(status("/internal/v1/streams/users/changes", Environment.serviceToken("svc-home")))
                .isEqualTo(403);
        assertThatThrownBy(() -> platform(() -> Environment.serviceToken("unknown"))
                .send(List.of(write("1", "x")))).hasMessage("platform answered 403");
    }

    @Test
    void serviceTokensOpenNothingElse() throws Exception {
        assertThat(status("/api/v1/control/anything", Environment.serviceToken("svc-home"))).isEqualTo(401);
        assertThat(status("/api/v1/control/anything", Environment.token("zangar-api", "app", List.of())))
                .isEqualTo(403);
        assertThat(status("/actuator/prometheus", Environment.token("zangar-api", "app", List.of())))
                .isEqualTo(401);
        assertThat(status("/actuator/prometheus", Environment.token("zangar-metrics", "zangar-metrics", List.of())))
                .isEqualTo(403);
        assertThat(status("/actuator/health/readiness", null)).isEqualTo(200);
    }

    @Test
    void aMalformedOrOversizedBatchIsRefused() throws Exception {
        String token = Environment.serviceToken("svc-home");
        assertThat(post("{\"events\":[{\"eventId\":\"x\"}]}", token)).isEqualTo(400);
        assertThat(post("{}", token)).isEqualTo(400);
        Envelope event = write("1", "x");
        assertThat(post(Json.MAPPER.writeValueAsString(
                new Delivery.Batch(java.util.Collections.nCopies(101, event))), token)).isEqualTo(400);
    }

    @Test
    void metricsCountResultsWithoutPayloadsOrSenderChosenNames() throws Exception {
        write("1", "private-label");
        relay(asHome()).drain();
        domainTx.executeWithoutResult(tx -> outbox.append(Outbox.Change.of("reference.sender_chosen.name", "item",
                "9", Json.MAPPER.createObjectNode())));
        relay(asHome()).drain();
        String apiToken = Environment.token("zangar-api", "app", List.of("metrics-reader"));
        assertThat(get("/actuator/prometheus", apiToken).statusCode()).isEqualTo(401);
        String scraper = Environment.token("zangar-metrics", "zangar-metrics", List.of("metrics-reader"));
        assertThat(get("/api/v1/anything", scraper).statusCode()).isEqualTo(401);
        HttpResponse<String> metrics = get("/actuator/prometheus", scraper);
        assertThat(metrics.statusCode()).isEqualTo(200);
        assertThat(metrics.body()).contains("zangar_global_inbound_total", "type=\"reference.item.changed\"",
                "type=\"unknown\"").doesNotContain("private-label", "sender_chosen");
    }

    private HttpResponse<String> get(String path, String token) throws Exception {
        HttpRequest.Builder request = HttpRequest.newBuilder(base().resolve(path));
        if (token != null) {
            request.header("Authorization", "Bearer " + token);
        }
        return HttpClient.newHttpClient().send(request.build(), HttpResponse.BodyHandlers.ofString());
    }

    private int status(String path, String token) throws Exception {
        return get(path, token).statusCode();
    }

    private int post(String body, String token) throws Exception {
        HttpRequest request = HttpRequest.newBuilder(base().resolve("/internal/v1/events"))
                .header("Authorization", "Bearer " + token).header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body)).build();
        return HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.discarding()).statusCode();
    }
}
