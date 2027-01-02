package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;

import com.zangar.beauty.global.application.GlobalBackfill;
import com.zangar.beauty.global.application.GlobalErasure;
import com.zangar.beauty.global.application.GlobalRelay;
import com.zangar.beauty.global.application.GlobalSync;
import com.zangar.dbrouting.admin.RouteAdmin;
import com.zangar.dbrouting.registry.CityIds;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/**
 * The channel over two shards, with the runtime database role: each shard sends its own outbox, projections and
 * deletion state live on the primary, and an erasure reaches the rows of every shard.
 */
@SpringBootTest(properties = {"zangar.control.bootstrap-super-admins=ctl-1", "zangar.routing.replication=PT1H",
        "zangar.global.backfill-generation=1"})
@AutoConfigureMockMvc
@DirtiesContext
@Import(TestFeatureFlags.class)
class GlobalChannelShardedApiTest {
    private static final RoutedCluster CLUSTER = new RoutedCluster("almaty");
    private static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();
    private static final PlatformStub PLATFORM = new PlatformStub();

    static {
        new JdbcTemplate(CLUSTER.platform).update("INSERT INTO city (id, region_id, slug, name) "
                + "SELECT ?, id, 'taraz', 'taraz' FROM region LIMIT 1", CityIds.of("taraz"));
        new RouteAdmin(CLUSTER.platform, shard -> shard.code().equals("beauty-2") ? SECOND.owner() : CLUSTER.owner)
                .assignRoute("beauty", CityIds.of("taraz"), SECOND.logicalShard());
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        r.add("DB_URL", () -> "jdbc:postgresql://127.0.0.1:1/unused");
        r.add("DB_USER", () -> "unused");
        r.add("DB_PASSWORD", () -> "unused");
        r.add("zangar.routing.enabled", () -> "true");
        r.add("zangar.routing.primary-shard", () -> "beauty-1");
        r.add("zangar.routing.snapshot-file", () -> CLUSTER.snapshot.toString());
        r.add("zangar.routing.signing-key", () -> RoutedCluster.SIGNING_KEY);
        r.add("TEST_SHARD_USER", () -> RoutedCluster.RUNTIME_USER);
        r.add("TEST_SHARD_PASSWORD", () -> RoutedCluster.RUNTIME_PASSWORD);
        r.add("spring.flyway.enabled", () -> "false");
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
        PLATFORM.configure(r);
    }

    @Autowired MockMvc mvc;
    @Autowired GlobalRelay relay;
    @Autowired GlobalSync sync;
    @Autowired GlobalErasure erasure;
    @Autowired GlobalBackfill backfill;

    private final JdbcTemplate first = CLUSTER.sql;
    private final JdbcTemplate second = new JdbcTemplate(SECOND.owner());

    @Test
    void everyShardSendsItsOwnChangesAndAnErasureReachesAll() throws Exception {
        String member = "biz-" + UUID.randomUUID();
        String onFirst = salon("almaty", member);
        String other = "biz-" + UUID.randomUUID();
        String onSecond = salon("taraz", other);
        assertThat(second.queryForObject("SELECT count(*) FROM partner", Integer.class)).isOne();
        assertThat(second.queryForObject("SELECT count(*) FROM global_outbox "
                + "WHERE aggregate_type = 'company_profile'", Integer.class)).isOne();
        relay.send();
        assertThat(PLATFORM.last("companies.profile.changed", onFirst)).isNotNull();
        assertThat(PLATFORM.last("companies.profile.changed", onSecond)).isNotNull();
        assertThat(PLATFORM.ofType("trust.security_event.recorded"))
                .extracting(e -> e.get("payload").get("shard").asString()).contains("beauty-1", "beauty-2");

        PLATFORM.received.clear();
        while (backfill.step()) {
            relay.send();
        }
        relay.send();
        assertThat(backfill.complete()).isTrue();
        assertThat(PLATFORM.ofType("companies.profile.changed")).extracting(e -> e.get("aggregateId").asString())
                .containsExactlyInAnyOrder(onFirst, onSecond);

        // The member of the salon on the second shard: the answer and the purge must look there too.
        PLATFORM.publish("identity-beauty", "erasure", other, "{\"state\":\"PENDING\"}");
        sync.pull();
        erasure.work();
        relay.send();
        assertThat(PLATFORM.last("identity.erasure.blocked", other).get("payload").get("reason").asString())
                .isEqualTo("business_member");

        PLATFORM.publish("identity-beauty", "account", other, null);
        sync.pull();
        erasure.work();
        relay.send();
        assertThat(PLATFORM.last("identity.erasure.acknowledged", other)).isNotNull();
        assertThat(second.queryForObject("SELECT count(*) FROM partner_member WHERE subject = ?", Integer.class,
                other)).isZero();
        assertThat(first.queryForObject("SELECT count(*) FROM partner_member WHERE subject = ?", Integer.class,
                member)).isOne();
        assertThat(PLATFORM.last("companies.profile.changed", onSecond).get("payload").get("members").size()).isZero();
        assertThat(second.queryForObject("SELECT count(*) FROM global_erasure", Integer.class)).isZero();
    }

    private String salon(String city, String member) throws Exception {
        MockHttpServletRequestBuilder request = post("/api/v1/control/partners").with(control())
                .contentType("application/json")
                .content("{\"name\":\"Salon\",\"city\":\"" + city + "\",\"memberSubject\":\"" + member + "\"}");
        var response = mvc.perform(request).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(201);
        return PlatformStub.JSON.readTree(response.getContentAsString()).get("id").asString();
    }

    private static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }
}
