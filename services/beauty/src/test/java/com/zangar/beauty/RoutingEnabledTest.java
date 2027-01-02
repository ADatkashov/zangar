package com.zangar.beauty;

import static com.zangar.beauty.BookingTestBase.BARBER;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.dbrouting.domain.DomainRouting;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.registry.ShardState;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Shard routing switched on: the database, the order's city and the fail-closed behaviour. */
@SpringBootTest(properties = "zangar.control.bootstrap-super-admins=ctl-1")
@AutoConfigureMockMvc
// Its containers and pools are its own: release the context instead of keeping it cached.
@DirtiesContext
@Import(TestFeatureFlags.class)
class RoutingEnabledTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    private static final ObjectMapper JSON = new ObjectMapper();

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

    private record Offer(String service, String consumer) { }

    @Test
    void anOrderTakesTheCityOfItsServiceAndPassesTheFence() throws Exception {
        int almaty = orders("almaty");
        int astana = orders("astana");
        book(offer("astana"), "10:00").andExpect(status().isCreated());
        assertThat(orders("astana")).isEqualTo(astana + 1);
        assertThat(orders("almaty")).isEqualTo(almaty);
    }

    @Test
    void aCityWithoutARouteAndAFencedCityTakeNoOrders() throws Exception {
        book(offer("shymkent"), "10:00").andExpect(status().isServiceUnavailable());
        assertThat(orders("shymkent")).isZero();

        Offer almaty = offer("almaty");
        int before = orders("almaty");
        // The snapshot still says ACTIVE: only the shard's fence knows better and rejects the stale route.
        CLUSTER.setRouteState("almaty", ShardState.READ_ONLY);
        book(almaty, "11:00").andExpect(status().isServiceUnavailable());
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        refreshed();
        book(almaty, "11:00").andExpect(status().isServiceUnavailable());
        assertThat(orders("almaty")).isEqualTo(before);

        CLUSTER.setRouteState("almaty", ShardState.ACTIVE);
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        refreshed();
        book(almaty, "11:00").andExpect(status().isCreated());
        assertThat(orders("almaty")).isEqualTo(before + 1);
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
        return CLUSTER.sql.queryForObject("SELECT count(*) FROM appointment_request WHERE city = ? AND city_id = ?",
                Integer.class, city, CityIds.of(city));
    }

    private Offer offer(String city) throws Exception {
        String biz = "biz-" + UUID.randomUUID();
        ok(post("/api/v1/control/partners").with(jwt().jwt(j -> j.subject("ctl-1")
                        .audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"))),
                "{\"name\":\"S " + city + "\",\"city\":\"" + city + "\",\"addressText\":\"Abay 1\",\"memberSubject\":\""
                        + biz + "\"}");
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            days.append(weekday > 1 ? "," : "")
                    .append("{\"weekday\":" + weekday + ",\"startTime\":\"09:00:00\",\"endTime\":\"20:00:00\"}");
        }
        mvc.perform(put("/api/v1/partner/schedule").with(as(biz, "business")).contentType("application/json")
                .content("{\"days\":[" + days + "]}")).andExpect(status().isNoContent());
        ok(post("/api/v1/partner/specialists").with(as(biz, "business")), "{\"name\":\"Master\"}");
        String service = ok(post("/api/v1/partner/services").with(as(biz, "business")), "{\"categoryId\":\"" + BARBER
                + "\",\"titleRu\":\"Cut\",\"priceType\":\"fixed\",\"priceFromTenge\":5000,\"durationMinutes\":30,"
                + "\"bufferMinutes\":0,\"active\":true}").get("id").asString();
        return new Offer(service, "c-" + UUID.randomUUID());
    }

    private ResultActions book(Offer offer, String time) throws Exception {
        ZoneId zone = ZoneId.of("Asia/Almaty");
        String slot = ZonedDateTime.of(LocalDate.now(zone).plusDays(2), LocalTime.parse(time), zone)
                .toOffsetDateTime().toString();
        return mvc.perform(post("/api/v1/consumer/appointments").with(as(offer.consumer(), "consumer"))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + offer.service() + "\",\"slotStart\":\"" + slot + "\"}"));
    }

    private JsonNode ok(MockHttpServletRequestBuilder request, String content) throws Exception {
        return JSON.readTree(mvc.perform(request.contentType("application/json").content(content))
                .andExpect(status().is2xxSuccessful()).andReturn().getResponse().getContentAsString());
    }

    private static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }
}
