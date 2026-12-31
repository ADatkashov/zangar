package com.zangar.platformcore.security;

import static org.assertj.core.api.Assertions.assertThat;

import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.Jwt;

class MetricsTokenTest {
    private static final String ISSUER = "https://id.example/realms/zangar";

    private static boolean accepted(String audience, String client, String issuer) {
        Instant now = Instant.now();
        Jwt token = Jwt.withTokenValue("t").header("alg", "RS256").issuer(issuer).subject("sa")
                .audience(List.of(audience)).claim("azp", client).issuedAt(now).expiresAt(now.plusSeconds(300)).build();
        return !MetricsSecurityConfig.validator(ISSUER).validate(token).hasErrors();
    }

    @Test
    void onlyTheMetricsClientsOwnTokenReadsMetrics() {
        assertThat(accepted("zangar-metrics", "zangar-metrics", ISSUER)).isTrue();
        assertThat(accepted("zangar-api", "zangar-metrics", ISSUER)).isFalse();
        assertThat(accepted("zangar-metrics", "zangar-client", ISSUER)).isFalse();
        assertThat(accepted("zangar-metrics", "zangar-metrics", "https://other.example/realms/zangar")).isFalse();
    }
}
