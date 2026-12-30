package com.zangar.homeservices.account.infrastructure;

import com.sun.net.httpserver.HttpServer;
import com.zangar.homeservices.web.ApiException;
import java.net.InetSocketAddress;
import java.net.http.HttpClient;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.json.JsonMapper;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

/** Session revoke against a stub of Keycloak's Admin REST routes. */
class IdentityAdminSessionRevokeTest {
    private final List<String> requests = new CopyOnWriteArrayList<>();
    private HttpServer server;
    private IdentityAdminClientImpl client;

    @BeforeEach void start() throws Exception {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/", exchange -> {
            String path = exchange.getRequestURI().getPath();
            String method = exchange.getRequestMethod();
            requests.add(method + " " + path);
            int status = 404;
            String body = "";
            if (path.endsWith("/protocol/openid-connect/token")) {
                status = 200;
                body = "{\"access_token\":\"t\",\"expires_in\":300}";
            } else if (method.equals("GET") && path.equals("/admin/realms/z/users/me/sessions")) {
                status = 200;
                body = "[{\"id\":\"mine\",\"start\":1,\"lastAccess\":1}]";
            } else if (method.equals("DELETE") && path.equals("/admin/realms/z/sessions/mine")) {
                status = 204;
            }
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(status, status == 204 ? -1 : bytes.length);
            if (status != 204) exchange.getResponseBody().write(bytes);
            exchange.close();
        });
        server.start();
        client = new IdentityAdminClientImpl(new IdentityAdminClientImpl.Settings(
                "http://127.0.0.1:" + server.getAddress().getPort(), "z", "c", "s", "e"), HttpClient.newHttpClient(), JsonMapper.builder().build());
    }

    @AfterEach void stop() { server.stop(0); }

    @Test void ownSessionIsDeletedOnTheRealmRoute() {
        client.deleteSession("me", "mine");
        assertThat(requests).contains("DELETE /admin/realms/z/sessions/mine");
    }

    @Test void anotherUsersSessionIsNotFoundAndNeverDeleted() {
        assertThatThrownBy(() -> client.deleteSession("me", "theirs"))
                .isInstanceOfSatisfying(ApiException.class, e -> assertThat(e.status().value()).isEqualTo(404));
        assertThat(requests).noneMatch(r -> r.startsWith("DELETE"));
    }
}
