package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.sun.net.httpserver.HttpServer;
import com.zangar.beauty.partner.application.ProRoleService;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/** The `pro` role is assigned only after a valid code, exactly that role, and retried until Keycloak accepts it. */
class ProRoleGrantApiTest extends BookingTestBase {
    private static final List<String> MAPPINGS = new CopyOnWriteArrayList<>();
    private static final List<String> TOKEN_REQUESTS = new CopyOnWriteArrayList<>();
    private static volatile int mappingStatus = 204;
    private static final HttpServer KEYCLOAK = fakeKeycloak();

    private static HttpServer fakeKeycloak() {
        try {
            HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
            server.createContext("/", exchange -> {
                String body = new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8);
                String path = exchange.getRequestURI().getRawPath();
                byte[] reply = new byte[0];
                int status;
                if (path.equals("/realms/test/protocol/openid-connect/token")) {
                    TOKEN_REQUESTS.add(body);
                    reply = "{\"access_token\":\"admin-token\"}".getBytes(StandardCharsets.UTF_8);
                    status = 200;
                } else {
                    MAPPINGS.add(exchange.getRequestMethod() + " " + path + " "
                            + exchange.getRequestHeaders().getFirst("Authorization") + " "
                            + exchange.getRequestHeaders().getFirst("X-Zangar-Edge-Secret") + " " + body);
                    status = mappingStatus;
                }
                exchange.sendResponseHeaders(status, reply.length == 0 ? -1 : reply.length);
                exchange.getResponseBody().write(reply);
                exchange.close();
            });
            server.start();
            return server;
        } catch (IOException e) {
            throw new IllegalStateException(e);
        }
    }

    @DynamicPropertySource
    static void keycloak(DynamicPropertyRegistry r) {
        r.add("zangar.identity-roles.base-url", () -> "http://127.0.0.1:" + KEYCLOAK.getAddress().getPort());
        r.add("zangar.identity-roles.realm", () -> "test");
        r.add("zangar.identity-roles.client-id", () -> "zangar-beauty-roles");
        r.add("zangar.identity-roles.client-secret", () -> UUID.randomUUID().toString());
        r.add("zangar.identity-roles.edge-secret", () -> "edge");
        r.add("zangar.identity-roles.pro-role-id", () -> "role-pro-id");
    }

    @AfterAll
    static void stop() {
        KEYCLOAK.stop(0);
    }

    @Autowired ProRoleService proRoles;

    @BeforeEach
    void reset() {
        MAPPINGS.clear();
        TOKEN_REQUESTS.clear();
        mappingStatus = 204;
    }

    private String code(Salon salon, String specialist) throws Exception {
        return ok(post("/api/v1/partner/specialists/" + specialist + "/invite").with(as(salon.biz(), "business")))
                .get("code").asString();
    }

    private String accept(String subject, String role, String code) throws Exception {
        return ok(post("/api/v1/pro/invite/accept").with(as(subject, role))
                .contentType("application/json").content("{\"code\":\"" + code + "\"}")).get("proRole").asString();
    }

    private void makeDue() {
        jdbc.sql("UPDATE pro_role_grant SET next_attempt_at = current_timestamp - interval '1 minute'").update();
    }

    private List<String> events() {
        return jdbc.sql("SELECT action FROM specialist_account_event ORDER BY id").query(String.class).list();
    }

    @Test
    void validCodeAssignsOnlyTheProRoleOnce() throws Exception {
        Salon salon = salon("Grant");
        String code = code(salon, specialist(salon, "Aida"));
        assertThat(accept("c-1", "consumer", code)).isEqualTo("granted");
        assertThat(MAPPINGS).singleElement().asString()
                .startsWith("POST /admin/realms/test/users/c-1/role-mappings/realm Bearer admin-token edge [{")
                .contains("\"id\":\"role-pro-id\"", "\"name\":\"pro\"");
        assertThat(MAPPINGS.getFirst()).containsOnlyOnce("\"name\"");
        assertThat(TOKEN_REQUESTS).singleElement().asString()
                .startsWith("grant_type=client_credentials&client_id=zangar-beauty-roles&client_secret=");
        assertThat(events()).containsExactly("invited", "linked", "role_grant_pending", "role_granted");

        // A replayed code never assigns again, so a role removed by an operator stays removed.
        assertThat(accept("c-1", "consumer", code)).isEqualTo("granted");
        makeDue();
        proRoles.retryDue();
        assertThat(MAPPINGS).hasSize(1);
    }

    @Test
    void noCallWithoutAValidCodeOrWhenTheRoleIsAlreadyHeld() throws Exception {
        Salon salon = salon("None");
        mvc.perform(post("/api/v1/pro/invite/accept").with(as("c-1", "consumer"))
                        .contentType("application/json").content("{\"code\":\"AAAA-AAAA-AAAA-AAAA\"}"))
                .andExpect(status().isNotFound());
        assertThat(accept("p-1", "pro", code(salon, specialist(salon, "Aida")))).isEqualTo("granted");
        assertThat(MAPPINGS).isEmpty();
        assertThat(jdbc.sql("SELECT count(*) FROM pro_role_grant").query(Long.class).single()).isZero();
    }

    @Test
    void keycloakFailureStaysPendingAndIsRetriedWithBackoff() throws Exception {
        Salon salon = salon("Down");
        String code = code(salon, specialist(salon, "Aida"));
        mappingStatus = 503;
        assertThat(accept("c-1", "consumer", code)).isEqualTo("pending");
        proRoles.retryDue(); // not due yet
        assertThat(MAPPINGS).hasSize(1);
        assertThat(accept("c-1", "consumer", code)).isEqualTo("pending"); // the person may retry at once
        assertThat(MAPPINGS).hasSize(2);

        mappingStatus = 204;
        makeDue();
        proRoles.retryDue();
        proRoles.retryDue();
        assertThat(MAPPINGS).hasSize(3);
        assertThat(jdbc.sql("SELECT status FROM pro_role_grant").query(String.class).single()).isEqualTo("granted");
        assertThat(events()).containsExactly("invited", "linked", "role_grant_pending", "role_granted");
    }

    @Test
    void anUnlinkedAccountIsNeverGranted() throws Exception {
        Salon salon = salon("Gone");
        String aida = specialist(salon, "Aida");
        mappingStatus = 500;
        accept("c-1", "consumer", code(salon, aida));
        mvc.perform(delete("/api/v1/partner/specialists/" + aida + "/account").with(as(salon.biz(), "business")))
                .andExpect(status().isNoContent());
        mappingStatus = 204;
        makeDue();
        proRoles.retryDue();
        assertThat(MAPPINGS).hasSize(1);
        assertThat(jdbc.sql("SELECT status FROM pro_role_grant").query(String.class).single()).isEqualTo("cancelled");
    }
}
