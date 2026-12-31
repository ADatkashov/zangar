package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

import com.zangar.beauty.global.application.GlobalBackfill;
import com.zangar.beauty.global.application.GlobalErasure;
import com.zangar.beauty.global.application.GlobalReconciliation;
import com.zangar.beauty.global.application.GlobalRelay;
import com.zangar.beauty.global.application.GlobalSync;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * The channel on with identity, companies and cities off: only Control audit events leave, nothing is read back, and
 * neither a backfill nor a comparison sends anything about people or salons.
 */
@SpringBootTest(properties = "zangar.global.backfill-generation=1")
@AutoConfigureMockMvc
@DirtiesContext
@Import(TestFeatureFlags.class)
class GlobalChannelAuditOnlyApiTest {
    private static final PostgreSQLContainer<?> DATABASE = new PostgreSQLContainer<>("postgres:17");
    private static final PlatformStub PLATFORM = new PlatformStub();

    static {
        DATABASE.start();
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl-1");
        r.add("DB_URL", DATABASE::getJdbcUrl);
        r.add("DB_USER", DATABASE::getUsername);
        r.add("DB_PASSWORD", DATABASE::getPassword);
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
        r.add("spring.flyway.enabled", () -> "true");
        r.add("spring.flyway.url", DATABASE::getJdbcUrl);
        r.add("spring.flyway.user", DATABASE::getUsername);
        r.add("spring.flyway.password", DATABASE::getPassword);
        PLATFORM.configureChannel(r);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired GlobalRelay relay;
    @Autowired GlobalSync sync;
    @Autowired GlobalBackfill backfill;
    @Autowired GlobalReconciliation reconciliation;
    @Autowired ApplicationContext context;

    @Test
    void onlyAuditEventsLeaveWhileThePersonalPartsAreOff() throws Exception {
        String operator = "op-" + UUID.randomUUID();
        String member = "biz-" + UUID.randomUUID();
        String consumer = "consumer-" + UUID.randomUUID();
        String token = "token-" + UUID.randomUUID() + UUID.randomUUID();
        perform(post("/api/v1/control/admins").with(control()).contentType("application/json")
                .content("{\"subject\":\"" + operator + "\",\"displayName\":\"Secret Name\",\"role\":\"support\"}"),
                201);
        // No city registry is consulted: an unknown city is accepted as before the channel.
        perform(post("/api/v1/control/partners").with(control()).contentType("application/json")
                .content("{\"name\":\"Salon\",\"city\":\"any-town\",\"memberSubject\":\"" + member + "\"}"), 201);
        var client = jwt().jwt(j -> j.subject(consumer).claim("azp", "zangar-client"))
                .authorities(new SimpleGrantedAuthority("ROLE_consumer"));
        perform(put("/api/v1/notifications/devices").with(client).contentType("application/json")
                .content("{\"app\":\"client\",\"installationId\":\"" + UUID.randomUUID()
                        + "\",\"platform\":\"android\",\"token\":\"" + token + "\",\"locale\":\"ru\"}"), 204);
        perform(put("/api/v1/notifications/preferences?app=client").with(client).contentType("application/json")
                .content("{\"pushEnabled\":false}"), 200);

        relay.send();
        while (backfill.step()) {
            relay.send();
        }
        assertThat(reconciliation.run()).isEmpty();
        sync.pull();
        relay.send();

        assertThat(context.getBeanNamesForType(GlobalErasure.class)).isEmpty();
        assertThat(PLATFORM.received).isNotEmpty().allSatisfy(e -> {
            assertThat(e.get("type").asString()).isEqualTo("trust.security_event.recorded");
            assertThat(e.toString()).doesNotContain(consumer, member, token, "Secret Name");
        });
        assertThat(jdbc.sql("SELECT count(*) FROM global_outbox WHERE event_type <> 'trust.security_event.recorded'")
                .query(Long.class).single()).isZero();
        assertThat(PLATFORM.read).isEmpty();
        assertThat(PLATFORM.compared).isEmpty();
    }

    private void perform(MockHttpServletRequestBuilder request, int expected) throws Exception {
        var response = mvc.perform(request).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
    }

    private static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }
}
