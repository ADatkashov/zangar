package com.zangar.control;

import java.util.List;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;

/** Authorizes both session disclosure and backend forwarding with the same verified token claims. */
final class ControlAccess {
    /** Confidential OIDC client of this BFF; the login flow and the token check must agree on it. */
    static final String CLIENT_ID = "zangar-control-web";

    private final JwtDecoder decoder;

    ControlAccess(JwtDecoder decoder) {
        this.decoder = decoder;
    }

    // Scrapes never inherit permissions from a browser session.
    static boolean scrapeAllowed(JwtDecoder decoder, String header) {
        if (header == null || !header.startsWith("Bearer ") || header.length() > 8192) return false;
        try {
            Jwt token = decoder.decode(header.substring(7));
            if (token == null) return false;
            List<String> roles = token.getClaimAsStringList("roles");
            return "Bearer".equals(token.getClaimAsString("typ"))
                    && "zangar-monitoring".equals(token.getClaimAsString("azp"))
                    && token.getExpiresAt() != null && token.getExpiresAt().isAfter(java.time.Instant.now())
                    && token.getAudience() != null && token.getAudience().contains("zangar-metrics")
                    && roles != null && roles.contains("metrics-reader");
        } catch (JwtException | IllegalArgumentException ex) {
            return false;
        }
    }

    boolean allowed(OAuth2AuthorizedClient client) {
        if (client == null) return false;
        try {
            Jwt token = decoder.decode(client.getAccessToken().getTokenValue());
            List<String> roles = token.getClaimAsStringList("roles");
            return token.getSubject() != null && !token.getSubject().isBlank()
                    && token.getSubject().equals(client.getPrincipalName())
                    && "Bearer".equals(token.getClaimAsString("typ"))
                    && token.getExpiresAt() != null && token.getExpiresAt().isAfter(java.time.Instant.now())
                    && CLIENT_ID.equals(token.getClaimAsString("azp"))
                    && token.getAudience() != null && token.getAudience().containsAll(List.of("zangar-api", "zangar-control-api"))
                    && roles != null && roles.contains("control");
        } catch (JwtException | IllegalArgumentException e) {
            return false;
        }
    }
}
