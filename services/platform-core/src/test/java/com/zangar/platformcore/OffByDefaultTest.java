package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.platformcore.channel.domain.StreamDefinition;
import com.zangar.platformcore.security.ServiceClients;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.context.ApplicationContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/** With nothing configured but the database and Identity, the service accepts no one and publishes nothing. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
class OffByDefaultTest {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry registry) {
        registry.add("DB_URL", () -> Environment.url("platform_db"));
        registry.add("DB_USER", () -> "platform_core_app");
        registry.add("DB_PASSWORD", () -> Environment.PASSWORD);
        registry.add("OIDC_ISSUER", () -> Environment.ISSUER);
        registry.add("OIDC_JWK_SET_URI", () -> Environment.identity("/jwks").toString());
    }

    @LocalServerPort
    int port;

    @Autowired
    ApplicationContext context;

    @Test
    void noClientStreamOrHandlerExists() throws Exception {
        assertThat(context.getBeansOfType(StreamDefinition.class)).isEmpty();
        assertThat(context.getBeansOfType(InboundHandler.class)).isEmpty();
        HttpRequest request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port
                        + "/internal/v1/streams/reference/changes"))
                .header("Authorization", "Bearer " + Environment.serviceToken("svc-home")).build();
        assertThat(HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.discarding()).statusCode())
                .isEqualTo(403);
    }

    @Test
    void theAuditHasNoControlApi() throws Exception {
        HttpRequest request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port
                        + "/api/v1/control/security/audit/events"))
                .header("Authorization", "Bearer " + Environment.controlToken("op",
                        java.util.List.of("control"))).build();
        assertThat(HttpClient.newHttpClient().send(request, HttpResponse.BodyHandlers.discarding()).statusCode())
                .isEqualTo(404);
    }

    @Test
    void theClientListIsStrict() {
        assertThatThrownBy(() -> new ServiceClients("svc-home")).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> new ServiceClients("svc=platform")).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> new ServiceClients("a=home,a=beauty")).isInstanceOf(IllegalStateException.class);
    }
}
