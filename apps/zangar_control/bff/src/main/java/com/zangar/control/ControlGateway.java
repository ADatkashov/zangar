package com.zangar.control;

import jakarta.servlet.http.HttpServletRequest;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.nio.charset.StandardCharsets;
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
    private static final Duration CONNECT_TIMEOUT = Duration.ofSeconds(10);
    /** Stays below the Control app's cold-start deadline, so the browser still gets this gateway's answer. */
    private static final Duration UPSTREAM_TIMEOUT = Duration.ofSeconds(90);
    private static final int MAX_BODY_BYTES = 1_048_576;
    /** Beauty has the same `/api/v1/control/**` paths as Home Services, so its requests carry this prefix here. */
    private static final String BEAUTY = "/beauty";
    /** The platform feature-flags service, the third upstream. */
    private static final String FLAGS = "/flags";
    private static final String FLAGS_PATHS = "/flags/api/v1/control/feature-flags(/[a-z0-9_-]+([.][a-z0-9_-]+)*)?";
    private static final String HOME_PATHS = "/api/v1/(control/[a-zA-Z0-9_/-]+|me/security/[a-zA-Z0-9_/-]+|cities)";
    private static final String BEAUTY_PATHS = "/beauty/api/v1/(control/[a-zA-Z0-9_/-]+|catalog/categories)";

    private final String backend;
    /** Null when no Beauty service is configured: its paths then answer 404. */
    private final String beautyBackend;
    /** Null when no feature-flags service is configured, as for Beauty. */
    private final String flagsBackend;
    private final ControlAccess access;
    private final HttpClient client;

    @Bean static JwtDecoder controlDecoder(@Value("${control.issuer}") String issuer) {
        var decoder = NimbusJwtDecoder.withJwkSetUri(ControlWeb.https(issuer, false) + "/protocol/openid-connect/certs").build();
        decoder.setJwtValidator(JwtValidators.createDefaultWithIssuer(issuer));
        return decoder;
    }

    /** A bean only so that tests can see what goes upstream. Redirects are never followed with the operator's token. */
    @Bean static HttpClient controlUpstream() {
        return HttpClient.newBuilder().connectTimeout(CONNECT_TIMEOUT).followRedirects(HttpClient.Redirect.NEVER).build();
    }

    ControlGateway(HttpClient client, @Value("${control.backend}") String backend,
            @Value("${control.beauty-backend:}") String beautyBackend,
            @Value("${control.flags-backend:}") String flagsBackend, JwtDecoder decoder) {
        this.client = client;
        this.backend = ControlWeb.https(backend, true);
        this.beautyBackend = beautyBackend.isBlank() ? null : ControlWeb.https(beautyBackend, true);
        this.flagsBackend = flagsBackend.isBlank() ? null : ControlWeb.https(flagsBackend, true);
        this.access = new ControlAccess(decoder);
    }

    @GetMapping("/control/session")
    ResponseEntity<Void> session(@RegisteredOAuth2AuthorizedClient("control") OAuth2AuthorizedClient authorized, CsrfToken csrf) {
        if (!access.allowed(authorized)) return ResponseEntity.status(403).build();
        return ResponseEntity.ok().cacheControl(CacheControl.noStore()).header("X-CSRF-TOKEN", csrf.getToken()).build();
    }

    /**
     * The shard registry, read only, served by the feature-flags service. While that is not configured these routes
     * answer {@code registry_not_configured} and nothing is forwarded anywhere.
     */
    @GetMapping({"/api/v1/control/shard-registry", "/api/v1/control/shard-registry/changes",
            "/api/v1/control/shard-registry/migrations"})
    ResponseEntity<byte[]> registry(HttpServletRequest request,
            @RegisteredOAuth2AuthorizedClient("control") OAuth2AuthorizedClient authorized) {
        if (!access.allowed(authorized)) return ResponseEntity.status(403).build();
        if (flagsBackend == null) return problem(HttpStatus.SERVICE_UNAVAILABLE, "registry_not_configured");
        var upstream = relay(request, authorized, flagsBackend, request.getRequestURI());
        // A registry that does not accept the token must not look like an expired Control session.
        return upstream.getStatusCode().value() == 401 ? problem(HttpStatus.BAD_GATEWAY, "registry_rejected_token")
                : upstream;
    }

    private static ResponseEntity<byte[]> problem(HttpStatus status, String code) {
        return ResponseEntity.status(status).cacheControl(CacheControl.noStore()).contentType(MediaType.APPLICATION_JSON)
                .body(("{\"code\":\"" + code + "\"}").getBytes(StandardCharsets.UTF_8));
    }

    @RequestMapping(value = {"/api/v1/control/**", "/api/v1/me/security/**", "/api/v1/cities"},
            method = {RequestMethod.GET, RequestMethod.POST, RequestMethod.PUT, RequestMethod.PATCH, RequestMethod.DELETE})
    ResponseEntity<byte[]> forward(HttpServletRequest request,
            @RegisteredOAuth2AuthorizedClient("control") OAuth2AuthorizedClient authorized) {
        if (!access.allowed(authorized)) return ResponseEntity.status(403).build();
        String path = request.getRequestURI();
        if (!path.matches(HOME_PATHS)) return ResponseEntity.badRequest().build();
        return relay(request, authorized, backend, path);
    }

    /** Same session, CSRF protection and token checks as above, with a second upstream. */
    @RequestMapping(value = {"/beauty/api/v1/control/**", "/beauty/api/v1/catalog/categories"},
            method = {RequestMethod.GET, RequestMethod.POST, RequestMethod.PUT, RequestMethod.PATCH, RequestMethod.DELETE})
    ResponseEntity<byte[]> forwardBeauty(HttpServletRequest request,
            @RegisteredOAuth2AuthorizedClient("control") OAuth2AuthorizedClient authorized) {
        if (!access.allowed(authorized)) return ResponseEntity.status(403).build();
        if (beautyBackend == null) return ResponseEntity.notFound().build();
        String path = request.getRequestURI();
        if (!path.matches(BEAUTY_PATHS)) return ResponseEntity.badRequest().build();
        ResponseEntity<byte[]> answer = relay(request, authorized, beautyBackend, path.substring(BEAUTY.length()));
        // A 401 would make the browser drop the whole console session; Beauty refusing the token is its own failure.
        if (answer.getStatusCode().value() == 401) return ResponseEntity.status(502).build();
        return answer;
    }

    /** Listing and switching only; the flag service authorizes the token itself and audits every change. */
    @RequestMapping(value = {"/flags/api/v1/control/**"}, method = {RequestMethod.GET, RequestMethod.PUT})
    ResponseEntity<byte[]> forwardFlags(HttpServletRequest request,
            @RegisteredOAuth2AuthorizedClient("control") OAuth2AuthorizedClient authorized) {
        if (!access.allowed(authorized)) return ResponseEntity.status(403).build();
        if (flagsBackend == null) return ResponseEntity.notFound().build();
        String path = request.getRequestURI();
        if (!path.matches(FLAGS_PATHS)) return ResponseEntity.badRequest().build();
        ResponseEntity<byte[]> answer = relay(request, authorized, flagsBackend, path.substring(FLAGS.length()));
        if (answer.getStatusCode().value() == 401) return ResponseEntity.status(502).build();
        return answer;
    }

    private ResponseEntity<byte[]> relay(HttpServletRequest request, OAuth2AuthorizedClient authorized,
            String upstreamOrigin, String path) {
        String query = request.getQueryString();
        try {
            byte[] body = request.getInputStream().readNBytes(MAX_BODY_BYTES + 1);
            if (body.length > MAX_BODY_BYTES) return ResponseEntity.status(413).build();
            if (body.length > 0 && (request.getContentType() == null
                    || !MediaType.APPLICATION_JSON.isCompatibleWith(MediaType.parseMediaType(request.getContentType())))) {
                return ResponseEntity.status(415).build();
            }
            var builder = HttpRequest.newBuilder(URI.create(upstreamOrigin + path + (query == null ? "" : "?" + query)))
                    .timeout(UPSTREAM_TIMEOUT).header("Accept", "application/json")
                    .header("Authorization", "Bearer " + authorized.getAccessToken().getTokenValue());
            if (body.length > 0) builder.header("Content-Type", "application/json");
            for (String name : List.of("Idempotency-Key", "If-Match", "Accept-Language")) {
                String value = request.getHeader(name);
                if (value != null) builder.header(name, value);
            }
            String correlation = request.getHeader("X-Correlation-Id");
            if (correlation != null && correlation.matches("[a-f0-9]{8}-[a-f0-9]{4}-4[a-f0-9]{3}-[89ab][a-f0-9]{3}-[a-f0-9]{12}")) {
                builder.header("X-Correlation-Id", correlation);
            }
            String parent = request.getHeader("traceparent");
            if (parent != null && parent.matches("00-(?!0{32}-)[a-f0-9]{32}-(?!0{16}-)[a-f0-9]{16}-0[01]")) {
                builder.header("traceparent", parent);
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
