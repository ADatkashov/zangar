package com.zangar.homeservices.security;

import java.net.ServerSocket;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Base64;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.JwtException;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.junit.jupiter.api.Assertions.assertTimeoutPreemptively;

/** An identity endpoint that accepts the connection and never answers must not hold the request thread. */
class JwkFetchTimeoutTest {
    private static String part(String json) {
        return Base64.getUrlEncoder().withoutPadding().encodeToString(json.getBytes(StandardCharsets.UTF_8));
    }

    @Test
    void keyFetchGivesUp() throws Exception {
        try (var silent = new ServerSocket(0)) {
            var decoder = new SecurityConfig().jwtDecoder(
                    "http://127.0.0.1:" + silent.getLocalPort() + "/jwks", "http://issuer", "zangar-api", List.of());
            String token = part("{\"alg\":\"RS256\",\"kid\":\"k\"}") + "." + part("{\"sub\":\"a\"}") + "." + part("signature");
            assertTimeoutPreemptively(Duration.ofSeconds(30),
                    () -> assertThatThrownBy(() -> decoder.decode(token)).isInstanceOf(JwtException.class));
        }
    }
}
