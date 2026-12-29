package com.zangar.control;

import static org.assertj.core.api.Assertions.assertThat;

import com.sun.net.httpserver.HttpServer;
import jakarta.servlet.http.HttpSessionEvent;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Map;
import org.junit.jupiter.api.Test;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockHttpSession;
import org.springframework.security.authentication.TestingAuthenticationToken;
import org.springframework.security.oauth2.client.web.HttpSessionOAuth2AuthorizedClientRepository;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.registration.ClientRegistration;
import org.springframework.security.oauth2.core.AuthorizationGrantType;
import org.springframework.security.oauth2.core.OAuth2AccessToken;
import org.springframework.security.oauth2.core.OAuth2RefreshToken;

class RevokeOnSessionEndTest {
    @Test void endingTheWebSessionEndsTheIdentitySession() throws Exception {
        var bodies = new ArrayList<String>();
        var server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/logout", exchange -> {
            bodies.add(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            exchange.sendResponseHeaders(204, -1);
            exchange.close();
        });
        server.start();
        try {
            var listener = new RevokeOnSessionEnd(
                    URI.create("http://127.0.0.1:" + server.getAddress().getPort() + "/logout"), "s&cret", Runnable::run);
            var registration = ClientRegistration.withRegistrationId("control").clientId(ControlAccess.CLIENT_ID)
                    .authorizationGrantType(AuthorizationGrantType.AUTHORIZATION_CODE)
                    .redirectUri("https://control.test/cb").authorizationUri("https://id.test/a")
                    .tokenUri("https://id.test/t").build();
            var session = new MockHttpSession();
            // Stored the way the running application stores it, so a changed attribute name fails here.
            var request = new MockHttpServletRequest();
            request.setSession(session);
            new HttpSessionOAuth2AuthorizedClientRepository().saveAuthorizedClient(new OAuth2AuthorizedClient(registration,
                    "operator",
                    new OAuth2AccessToken(OAuth2AccessToken.TokenType.BEARER, "a", Instant.now(), Instant.now().plusSeconds(60)),
                    new OAuth2RefreshToken("r-token", Instant.now())), new TestingAuthenticationToken("operator", null),
                    request, new MockHttpServletResponse());

            listener.sessionDestroyed(new HttpSessionEvent(session));
            listener.sessionDestroyed(new HttpSessionEvent(new MockHttpSession())); // never signed in: nothing to end

            assertThat(bodies).containsExactly("client_id=zangar-control-web&client_secret=s%26cret&refresh_token=r-token");
        } finally {
            server.stop(0);
        }
    }
}
