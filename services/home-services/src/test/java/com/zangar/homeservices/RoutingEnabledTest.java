package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.registry.ShardState;
import com.zangar.homeservices.realtime.infrastructure.PostgresSignalListener;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.config.AutowireCapableBeanFactory;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

/** Shard routing switched on: the database, the order's city and the fail-closed behaviour. */
@SpringBootTest(properties = "zangar.control.bootstrap-super-admins=ctl")
@AutoConfigureMockMvc
// Its containers and pools are its own: release the context instead of keeping it cached.
@DirtiesContext
class RoutingEnabledTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        // The routed service must never touch spring.datasource: nothing listens there.
        r.add("DB_URL", () -> "jdbc:postgresql://127.0.0.1:1/unused");
        r.add("DB_USER", () -> "unused");
        r.add("DB_PASSWORD", () -> "unused");
        r.add("zangar.routing.enabled", () -> "true");
        r.add("zangar.routing.snapshot-file", () -> CLUSTER.snapshot.toString());
        r.add("zangar.routing.signing-key", () -> RoutedCluster.SIGNING_KEY);
        r.add("zangar.routing.refresh", () -> "PT0.2S");
        r.add("TEST_SHARD_USER", () -> RoutedCluster.RUNTIME_USER);
        r.add("TEST_SHARD_PASSWORD", () -> RoutedCluster.RUNTIME_PASSWORD);
        // As in the migration job: the schema owner migrates, then the shard infrastructure is installed again.
        r.add("spring.flyway.enabled", () -> "true");
        r.add("spring.flyway.url", CLUSTER.shardServer::getJdbcUrl);
        r.add("spring.flyway.user", CLUSTER.shardServer::getUsername);
        r.add("spring.flyway.password", CLUSTER.shardServer::getPassword);
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
    }

    @Autowired MockMvc mvc;
    @Autowired DomainRouting routing;
    @Autowired io.micrometer.core.instrument.MeterRegistry meters;
    @Autowired com.zangar.dbrouting.metrics.RoutingMetrics shardMetrics;
    @Autowired AutowireCapableBeanFactory beans;

    private record Offer(String service, String consumer) { }

    @Test
    void anOrderTakesTheCityOfItsServiceAndPassesTheFence() throws Exception {
        int almaty = orders("almaty");
        int astana = orders("astana");
        book(offer("astana"), 10).andExpect(status().isCreated());
        assertThat(orders("astana")).isEqualTo(astana + 1);
        assertThat(orders("almaty")).isEqualTo(almaty);
    }

    @Test
    void aCityWithoutARouteAndAFencedCityTakeNoOrders() throws Exception {
        book(offer("shymkent"), 10).andExpect(status().isServiceUnavailable());
        assertThat(orders("shymkent")).isZero();

        Offer almaty = offer("almaty");
        int before = orders("almaty");
        // The snapshot still says ACTIVE: only the shard's fence knows better and rejects the stale route.
        CLUSTER.setRouteState("almaty", ShardState.READ_ONLY);
        book(almaty, 11).andExpect(status().isServiceUnavailable());
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        refreshed();
        book(almaty, 11).andExpect(status().isServiceUnavailable());
        assertThat(orders("almaty")).isEqualTo(before);

        CLUSTER.setRouteState("almaty", ShardState.ACTIVE);
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        refreshed();
        book(almaty, 11).andExpect(status().isCreated());
        assertThat(orders("almaty")).isEqualTo(before + 1);
    }

    @Test
    void theRealtimeListenerConnectsToTheShard() throws Exception {
        // A second listener: the application's own may already be running and idle.
        var listener = beans.createBean(PostgresSignalListener.class);
        try {
            listener.start(() -> true, () -> { });
            for (int i = 0; i < 100 && !listener.listening(); i++) {
                Thread.sleep(100);
            }
            assertThat(listener.listening()).isTrue();
        } finally {
            beans.destroyBean(listener);
        }
    }

    @Test
    void theRoutedInstanceExportsShardRegistryAndPoolMeters() throws Exception {
        ready(200);
        shardMetrics.sample();
        assertThat(meters.get("zangar.routing.shard.up").tag("shard", "home-1").gauge().value()).isEqualTo(1);
        // As the runtime role, which cannot read the Flyway history itself.
        assertThat(meters.get("zangar.db.schema.version").tag("shard", "home-1").gauge().value()).isGreaterThan(100);
        assertThat(meters.get("zangar.db.schema.failed").tag("shard", "home-1").gauge().value()).isZero();
        assertThat(meters.get("zangar.routing.registry.expires.seconds").gauge().value()).isPositive();
        assertThat(meters.get("hikaricp.connections.max").tag("pool", "shard-home-1-main").gauge().value())
                .isPositive();
    }

    @Test
    void anInvalidOrExpiredSnapshotFailsClosedAndRecovers() throws Exception {
        ready(200);
        String good = CLUSTER.document();
        for (String broken : List.of(good.replaceFirst("\\\\\"version\\\\\":", "\\\\\"version\\\\\":9"), "{}", "not json")) {
            assertThat(broken).isNotEqualTo(good);
            CLUSTER.publish(broken);
            refreshed();
            ready(503);
        }
        CLUSTER.export(Instant.now().minusSeconds(1));
        refreshed();
        ready(503);
        // Expiry is enforced on the cached copy too, not only when the file is read.
        CLUSTER.export(Instant.now().plusSeconds(2));
        refreshed();
        ready(200);
        Thread.sleep(2000);
        ready(503);
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        refreshed();
        ready(200);
    }

    private void ready(int status) throws Exception {
        mvc.perform(get("/actuator/health/readiness")).andExpect(status().is(status));
    }

    private static void refreshed() throws InterruptedException {
        Thread.sleep(400);
    }

    private int orders(String city) {
        return CLUSTER.sql.queryForObject("SELECT count(*) FROM booking_request b JOIN service_offer o ON o.id = b.offer_id"
                + " WHERE o.city = ? AND b.city_id = ?", Integer.class, city, CityIds.of(city));
    }

    private Offer offer(String city) throws Exception {
        String biz = "biz-" + UUID.randomUUID();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"M " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated());
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"name\":\"Master\"}")).andExpect(status().isCreated());
        String body = mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))
                        .contentType("application/json").content("{\"city\":\"" + city + "\",\"title\":\"Tap\","
                                + "\"summary\":\"Swap\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":6000,\"masterName\":\"Almat\",\"workStart\":\"09:00\","
                                + "\"workEnd\":\"13:00\",\"slotMinutes\":60}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return new Offer(BookingApiTest.JSON.readTree(body).get("id").asString(), "c-" + UUID.randomUUID());
    }

    private ResultActions book(Offer offer, int hour) throws Exception {
        return mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(offer.consumer(), "consumer"))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + offer.service() + "\",\"slot\":\"" + BookingApiTest.slot(5, hour)
                        + "\",\"street\":\"Abay 1\",\"apartment\":\"1\"}"));
    }
}
