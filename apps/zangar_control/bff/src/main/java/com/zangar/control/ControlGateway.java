package com.zangar.control;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.http.*;
import org.springframework.security.oauth2.client.OAuth2AuthorizedClient;
import org.springframework.security.oauth2.client.annotation.RegisteredOAuth2AuthorizedClient;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.security.web.csrf.CsrfToken;
import org.springframework.web.bind.annotation.*;

@org.springframework.context.annotation.Profile("!setup")
@RestController
class ControlGateway {
    private final String backend;
    private final JwtDecoder decoder;
    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10))
            .followRedirects(HttpClient.Redirect.NEVER).build();

    @Bean static JwtDecoder controlDecoder(@Value("${control.issuer}") String issuer) {
        var decoder = NimbusJwtDecoder.withJwkSetUri(ControlWeb.https(issuer, false) + "/protocol/openid-connect/certs").build();
        decoder.setJwtValidator(JwtValidators.createDefaultWithIssuer(issuer));
        return decoder;
    }

    ControlGateway(@Value("${control.backend}") String backend, JwtDecoder decoder) {
        this.backend = ControlWeb.https(backend, true);
        this.decoder = decoder;
    }

    private boolean allowed(OAuth2AuthorizedClient client) {
        if (client == null) return false;
        try {
            Jwt token = decoder.decode(client.getAccessToken().getTokenValue());
            List<String> roles = token.getClaimAsStringList("roles");
            return token.getSubject() != null && !token.getSubject().isBlank()
                    && token.getSubject().equals(client.getPrincipalName())
                    && "Bearer".equals(token.getClaimAsString("typ"))
                    && token.getExpiresAt() != null && token.getExpiresAt().isAfter(java.time.Instant.now())
                    && "zangar-control-web".equals(token.getClaimAsString("azp"))
                    && token.getAudience() != null && token.getAudience().containsAll(List.of("zangar-api", "zangar-control-api"))
                    && roles != null && roles.contains("control");
        } catch (JwtException | IllegalArgumentException e) {
            return false;
        }
    }

    @GetMapping("/control/session")
    ResponseEntity<Void> session(@RegisteredOAuth2AuthorizedClient("control") OAuth2AuthorizedClient authorized, CsrfToken csrf) {
        if (!allowed(authorized)) return ResponseEntity.status(403).build();
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header("X-CSRF-TOKEN", csrf.getToken()).build();
    }

    @RequestMapping(value = {"/api/v1/control/**", "/api/v1/me/security/**", "/api/v1/cities"},
            method = {RequestMethod.GET, RequestMethod.POST, RequestMethod.PUT, RequestMethod.PATCH, RequestMethod.DELETE})
    ResponseEntity<byte[]> forward(HttpServletRequest request,
            @RegisteredOAuth2AuthorizedClient("control") OAuth2AuthorizedClient authorized) {
        if (!allowed(authorized)) return ResponseEntity.status(403).build();
        String path = request.getRequestURI();
        if (!path.matches("/api/v1/(control/[a-zA-Z0-9_/-]+|me/security/[a-zA-Z0-9_/-]+|cities)")) {
            return ResponseEntity.badRequest().build();
        }
        String query = request.getQueryString();
        try {
            byte[] body = request.getInputStream().readNBytes(1_048_577);
            if (body.length > 1_048_576) return ResponseEntity.status(413).build();
            if (body.length > 0 && (request.getContentType() == null
                    || !MediaType.APPLICATION_JSON.isCompatibleWith(MediaType.parseMediaType(request.getContentType())))) {
                return ResponseEntity.status(415).build();
            }
            var builder = HttpRequest.newBuilder(URI.create(backend + path + (query == null ? "" : "?" + query)))
                    .timeout(Duration.ofSeconds(90)).header("Accept", "application/json")
                    .header("Authorization", "Bearer " + authorized.getAccessToken().getTokenValue());
            if (body.length > 0) builder.header("Content-Type", "application/json");
            for (String name : List.of("Idempotency-Key", "If-Match", "Accept-Language")) {
                String value = request.getHeader(name);
                if (value != null) builder.header(name, value);
            }
            var upstream = client.send(builder.method(request.getMethod(), HttpRequest.BodyPublishers.ofByteArray(body)).build(),
                    HttpResponse.BodyHandlers.ofByteArray());
            if (upstream.statusCode() >= 300 && upstream.statusCode() < 400) return ResponseEntity.status(502).build();
            return ResponseEntity.status(upstream.statusCode()).cacheControl(CacheControl.noStore())
                    .contentType(MediaType.APPLICATION_JSON).body(upstream.body());
        } catch (IllegalArgumentException invalid) {
            return ResponseEntity.badRequest().build();
        } catch (IOException failure) {
            return ResponseEntity.status(502).build();
        } catch (InterruptedException interrupted) {
            Thread.currentThread().interrupt();
            return ResponseEntity.status(503).build();
        }
    }
}
