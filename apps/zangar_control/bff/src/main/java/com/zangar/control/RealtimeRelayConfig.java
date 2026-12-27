package com.zangar.control;

import java.net.URI;
import java.time.Duration;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.http.server.ServletServerHttpRequest;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientProvider;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClientProviderBuilder;
import org.springframework.security.oauth2.client.web.OAuth2AuthorizedClientRepository;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.config.annotation.EnableWebSocket;
import org.springframework.web.socket.config.annotation.WebSocketConfigurer;
import org.springframework.web.socket.config.annotation.WebSocketHandlerRegistry;
import org.springframework.web.socket.server.HandshakeInterceptor;

/** Wires the realtime relay: who may open {@code /ws} and where it leads. */
@Profile("!setup")
@Configuration
@EnableWebSocket
class RealtimeRelayConfig {
    /** The Home Services socket, derived from the one configured upstream (https only, so always wss). */
    record Upstream(URI url) {
        static Upstream of(String backend) {
            return new Upstream(URI.create("wss" + ControlWeb.https(backend, true).substring("https".length()) + "/ws"));
        }
    }

    @Bean Upstream realtimeUpstream(@Value("${control.backend}") String backend) {
        return Upstream.of(backend);
    }

    @Bean OAuth2AuthorizedClientProvider realtimeRenewal() {
        return OAuth2AuthorizedClientProviderBuilder.builder()
                .refreshToken(refresh -> refresh.clockSkew(RealtimeTokens.RENEW_BEFORE)).build();
    }

    @Bean RealtimeTokens realtimeTokens(OAuth2AuthorizedClientRepository clients,
            OAuth2AuthorizedClientProvider realtimeRenewal, JwtDecoder decoder) {
        return new RealtimeTokens(clients, realtimeRenewal, new ControlAccess(decoder));
    }

    @Bean(destroyMethod = "close") RealtimeRelay realtimeRelay(Upstream upstream, RealtimeTokens tokens,
            @Value("${control.realtime.sweep:PT5S}") Duration sweep,
            @Value("${control.realtime.sign-in-timeout:PT10S}") Duration signInTimeout) {
        return new RealtimeRelay(upstream.url(), tokens, sweep, signInTimeout);
    }

    @Bean WebSocketConfigurer realtimeEndpoint(RealtimeRelay relay, RealtimeTokens tokens,
            @Value("${control.origin}") String origin) {
        return (WebSocketHandlerRegistry registry) -> registry.addHandler(relay, "/ws")
                .addInterceptors(gate(ControlWeb.https(origin, true), tokens))
                .setAllowedOrigins(origin);
    }

    /**
     * Cross-site WebSocket hijacking: the browser attaches the session cookie to a socket opened by any page, so the
     * Origin must be present and ours. The security chain has already required a signed-in session.
     */
    private static HandshakeInterceptor gate(String origin, RealtimeTokens tokens) {
        return new HandshakeInterceptor() {
            @Override
            public boolean beforeHandshake(ServerHttpRequest request, ServerHttpResponse response,
                    WebSocketHandler handler, Map<String, Object> attributes) {
                var session = request instanceof ServletServerHttpRequest servlet
                        ? servlet.getServletRequest().getSession(false) : null;
                if (origin.equals(request.getHeaders().getFirst("Origin")) && session != null
                        && request.getPrincipal() instanceof Authentication operator
                        && tokens.current(session, operator) != null) {
                    attributes.put(RealtimeRelay.SESSION, session);
                    attributes.put(RealtimeRelay.OPERATOR, operator);
                    return true;
                }
                response.setStatusCode(HttpStatus.FORBIDDEN);
                return false;
            }

            @Override
            public void afterHandshake(ServerHttpRequest request, ServerHttpResponse response,
                    WebSocketHandler handler, Exception failure) {
                // Nothing to release.
            }
        };
    }
}
