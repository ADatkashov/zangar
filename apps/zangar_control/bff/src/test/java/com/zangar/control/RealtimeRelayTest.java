package com.zangar.control;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;

import java.net.URI;
import java.net.http.HttpResponse;
import java.nio.ByteBuffer;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.concurrent.ExecutionException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.context.annotation.Import;
import org.springframework.security.oauth2.client.ClientAuthorizationException;
import org.springframework.security.oauth2.client.OAuth2AuthorizationContext;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientProvider;
import org.springframework.security.oauth2.core.OAuth2Error;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.convention.TestBean;
import org.springframework.test.context.bean.override.mockito.MockitoBean;

/** The relay end to end: a real server, the real JDK upstream client and a fake Home Services socket. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.DEFINED_PORT, properties = {
        "control.issuer=https://identity.test/realms/dev", "control.origin=https://control.test",
        "control.backend=https://home.test", "control.secret=test-only",
        "control.realtime.sweep=PT0.1S", "control.realtime.sign-in-timeout=PT2S"})
@Import(RealtimeTestServer.class)
@ExtendWith(OutputCaptureExtension.class)
class RealtimeRelayTest {
    static final String ORIGIN = "https://control.test";
    private static final int PORT = RealtimeTestServer.freePort();
    private static final String CONNECT = "CONNECT\naccept-version:1.0,1.1,1.2\nheart-beat:10000,10000\n"
            + "Authorization:Bearer evil\nlogin:evil\n\n\0";
    private static final String SUBSCRIBE = "SUBSCRIBE\ndestination:/user/queue/events\nid:sub-0\n\n\0";

    @Autowired RealtimeTestServer.FakeUpstream upstream;
    @MockitoBean JwtDecoder decoder;
    @MockitoBean(name = "realtimeRenewal") OAuth2AuthorizedClientProvider renewal;
    @TestBean(name = "realtimeUpstream") RealtimeRelayConfig.Upstream target;

    private final List<RealtimeTestServer.Browser> opened = new ArrayList<>();
    private RealtimeTestServer server;

    static RealtimeRelayConfig.Upstream target() {
        return new RealtimeRelayConfig.Upstream(URI.create("ws://127.0.0.1:" + PORT + "/fake-upstream"));
    }

    @DynamicPropertySource
    static void port(DynamicPropertyRegistry registry) {
        registry.add("server.port", () -> PORT);
    }

    @BeforeEach
    void setUp() {
        server = new RealtimeTestServer(PORT);
        upstream.reset();
        when(decoder.decode(anyString())).thenAnswer(call -> {
            String value = call.getArgument(0);
            if (value.startsWith("revoked")) throw new JwtException("revoked");
            return Jwt.withTokenValue(value).header("alg", "RS256").subject("operator").claim("typ", "Bearer")
                    .claim("roles", List.of("control")).claim("azp", "zangar-control-web")
                    .audience(List.of("zangar-api", "zangar-control-api"))
                    .expiresAt(Instant.now().plusSeconds(300)).build();
        });
    }

    @AfterEach
    void tearDown() {
        opened.forEach(RealtimeTestServer.Browser::abort);
    }

    private RealtimeTestServer.Browser open(String cookie) throws Exception {
        var browser = server.socket(cookie, ORIGIN);
        opened.add(browser);
        return browser;
    }

    private RealtimeTestServer.Browser connected(String cookie) throws Exception {
        var browser = open(cookie);
        browser.send(CONNECT);
        assertThat(upstream.next()).startsWith("CONNECT\n");
        assertThat(browser.next()).startsWith("CONNECTED\n");
        return browser;
    }

    private void refusedHandshake(String cookie, String origin, int status) {
        try {
            opened.add(server.socket(cookie, origin));
            throw new AssertionError("handshake accepted");
        } catch (ExecutionException refused) {
            HttpResponse<?> response = ((java.net.http.WebSocketHandshakeException) refused.getCause()).getResponse();
            assertThat(response.statusCode()).isEqualTo(status);
        } catch (Exception other) {
            throw new AssertionError(other);
        }
    }

    @Test
    void handshakeRequiresSessionOwnOriginAndOperatorAccess() throws Exception {
        String cookie = server.login("access-1");
        refusedHandshake(null, ORIGIN, 401);
        refusedHandshake(cookie, null, 403);
        refusedHandshake(cookie, "https://evil.test", 403);
        refusedHandshake(cookie, ORIGIN + ".evil.test", 403);
        refusedHandshake(cookie, "http://control.test", 403);
        refusedHandshake(server.login("revoked-1"), ORIGIN, 403);
        assertThat(upstream.opened()).isZero();
    }

    @Test
    void relaysTheProtocolAndSignsInWithTheSessionToken(CapturedOutput output) throws Exception {
        var browser = open(server.login("access-secret"));
        browser.send(CONNECT);

        String connect = upstream.next();
        assertThat(connect).isEqualTo("CONNECT\naccept-version:1.0,1.1,1.2\nheart-beat:10000,10000\n"
                + "Authorization:Bearer access-secret\n\n\0");
        assertThat(upstream.origin()).isNull();
        assertThat(browser.next()).startsWith("CONNECTED\n").doesNotContain("access-secret");

        browser.send(SUBSCRIBE.replace("id:sub-0\n", "id:sub-0\nAuthorization:Bearer evil\nselector:x\n"));
        assertThat(upstream.next()).isEqualTo(SUBSCRIBE);
        upstream.push("MESSAGE\ndestination:/user/queue/events\n\n{\"topic\":\"order\"}\0");
        assertThat(browser.next()).contains("\"topic\":\"order\"");
        browser.send("\n");
        assertThat(upstream.next()).isEqualTo("\n");
        upstream.push("\n");
        assertThat(browser.next()).isEqualTo("\n");
        browser.send("UNSUBSCRIBE\nid:sub-0\n\n\0");
        assertThat(upstream.next()).isEqualTo("UNSUBSCRIBE\nid:sub-0\n\n\0");
        browser.send("DISCONNECT\nreceipt:disconnect-0\n\n\0");
        assertThat(upstream.next()).isEqualTo("DISCONNECT\nreceipt:disconnect-0\n\n\0");

        browser.close();
        upstream.awaitClosed();
        assertThat(output.getAll()).doesNotContain("access-secret");
    }

    @Test
    void anythingElseClosesBothSides() throws Exception {
        String cookie = server.login("access-1");
        for (String frame : List.of(
                "SEND\ndestination:/app/session.refresh\nAuthorization:Bearer evil\n\n\0",
                "SEND\ndestination:/queue/events-user1\n\nx\0",
                "SUBSCRIBE\ndestination:/queue/events-userabc\nid:s\n\n\0",
                "ACK\nid:1\n\n\0",
                "BEGIN\ntransaction:t\n\n\0",
                "not a frame",
                CONNECT)) {
            upstream.reset();
            var browser = connected(cookie);
            browser.send(frame);
            browser.awaitClosed();
            upstream.awaitClosed();
            assertThat(upstream.drain()).noneMatch(sent -> sent.contains("evil"));
        }
        upstream.reset();
        var early = open(cookie);
        early.send(SUBSCRIBE);
        early.awaitClosed();
        var binary = open(cookie);
        binary.socket().sendBinary(ByteBuffer.wrap(new byte[] {1}), true);
        binary.awaitClosed();
        var huge = open(cookie);
        huge.send("x".repeat(20_000));
        huge.awaitClosed();
        assertThat(upstream.opened()).isZero();
    }

    @Test
    void renewsTheUpstreamTokenFromTheSession(CapturedOutput output) throws Exception {
        var browser = connected(server.login("access-1"));
        when(renewal.authorize(any())).thenAnswer(call -> {
            OAuth2AuthorizationContext context = call.getArgument(0);
            var held = context.getAuthorizedClient();
            return held.getAccessToken().getTokenValue().equals("access-1")
                    ? new OAuth2AuthorizedClient(held.getClientRegistration(), held.getPrincipalName(),
                            RealtimeTestServer.token("access-2"), held.getRefreshToken())
                    : null;
        });

        assertThat(upstream.next()).isEqualTo(
                "SEND\ndestination:/app/session.refresh\nAuthorization:Bearer access-2\ncontent-length:0\n\n\0");
        Thread.sleep(400);
        assertThat(upstream.drain()).isEmpty();
        assertThat(browser.isClosed()).isFalse();
        assertThat(output.getAll()).doesNotContain("access-2");
    }

    @Test
    void refusedRefreshTokenEndsTheRelay() throws Exception {
        var browser = connected(server.login("access-1"));
        when(renewal.authorize(any())).thenThrow(
                new ClientAuthorizationException(new OAuth2Error("invalid_grant"), "control"));
        browser.awaitClosed();
        upstream.awaitClosed();
    }

    @Test
    void logoutClosesEverySocketOfThatSessionOnly() throws Exception {
        String cookie = server.login("access-1");
        var first = connected(cookie);
        var second = connected(cookie);
        var other = connected(server.login("access-9"));

        server.logout(cookie);

        first.awaitClosed();
        second.awaitClosed();
        upstream.awaitClosed();
        upstream.awaitClosed();
        assertThat(other.isClosed()).isFalse();
    }

    @Test
    void upstreamEndingEndsTheBrowserSocket() throws Exception {
        var browser = connected(server.login("access-1"));
        upstream.disconnect();
        browser.awaitClosed();
    }

    @Test
    void connectionsPerSessionAreBounded() throws Exception {
        String cookie = server.login("access-1");
        List<RealtimeTestServer.Browser> tabs = new ArrayList<>();
        for (int i = 0; i < RealtimeRelay.MAX_PER_SESSION; i++) tabs.add(connected(cookie));
        var extra = open(cookie);
        assertThat(extra.awaitClosed()).isEqualTo(1013);
        assertThat(tabs).noneMatch(RealtimeTestServer.Browser::isClosed);
        tabs.get(0).close();
        upstream.awaitClosed();
        connected(cookie);
    }

    @Test
    void aSocketThatNeverSignsInIsClosed() throws Exception {
        open(server.login("access-1")).awaitClosed();
        assertThat(upstream.opened()).isZero();
    }

    @Test
    void upstreamIsAlwaysTlsOnTheConfiguredHost() {
        assertThat(RealtimeRelayConfig.Upstream.of("https://home.test:8443").url())
                .isEqualTo(URI.create("wss://home.test:8443/ws"));
        org.junit.jupiter.api.Assertions.assertThrows(IllegalArgumentException.class,
                () -> RealtimeRelayConfig.Upstream.of("http://home.test"));
    }
}
