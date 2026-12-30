package com.zangar.control;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.oauth2.jwt.*;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest(properties = {"control.issuer=https://identity.test/realms/dev", "control.origin=https://control.test",
        "control.backend=https://home.test", "control.secret=test-only"})
@AutoConfigureMockMvc
@org.springframework.boot.micrometer.metrics.test.autoconfigure.AutoConfigureMetrics(export = true)
class ControlWebTest {
    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;

    @Test void anonymousRequestsDoNotRedirectToHtml() throws Exception {
        mvc.perform(get("/control/session")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/control/reviews")).andExpect(status().isUnauthorized());
        mvc.perform(put("/api/v1/control/reviews/1/publication").with(oidcLogin())).andExpect(status().isForbidden());
        mvc.perform(post("/logout").with(oidcLogin())).andExpect(status().isForbidden());
        mvc.perform(post("/logout").with(oidcLogin()).with(csrf())).andExpect(status().isNoContent());
    }

    @Test void scrapeRequiresDedicatedAccessTokenEvenForOperator() throws Exception {
        String endpoint = "/actuator/prometheus";
        mvc.perform(get(endpoint)).andExpect(status().isUnauthorized());
        mvc.perform(get(endpoint).with(oidcLogin())).andExpect(status().isForbidden());
        when(decoder.decode("operator")).thenReturn(access("control", List.of("zangar-api")));
        mvc.perform(get(endpoint).header("Authorization", "Bearer operator")).andExpect(status().isUnauthorized());
        when(decoder.decode("scrape")).thenReturn(Jwt.withTokenValue("scrape")
                .header("alg", "RS256").subject("monitor").claim("typ", "Bearer")
                .claim("roles", List.of("metrics-reader")).claim("azp", "zangar-monitoring")
                .audience(List.of("zangar-metrics")).expiresAt(Instant.now().plusSeconds(60)).build());
        mvc.perform(get(endpoint).header("Authorization", "Bearer scrape")).andExpect(status().isOk())
                .andExpect(content().string(containsString("jvm_memory_used_bytes")));
    }

    @Test void responsesCarryTransportAndReferrerHeaders() throws Exception {
        mvc.perform(get("/control/session"))
                .andExpect(header().string("Strict-Transport-Security", containsString("max-age=")))
                .andExpect(header().string("Referrer-Policy", "no-referrer"))
                .andExpect(header().string("X-Frame-Options", "DENY"));
    }

    @Test void responsesCarryAContentSecurityPolicy() throws Exception {
        for (String path : List.of("/", "/control/session")) {
            mvc.perform(get(path))
                    .andExpect(header().string("Content-Security-Policy", containsString("default-src 'self'; ")))
                    .andExpect(header().string("Content-Security-Policy", containsString("frame-ancestors 'none'")))
                    .andExpect(header().string("Content-Security-Policy", containsString("object-src 'none'")))
                    .andExpect(header().string("Content-Security-Policy", containsString(
                            "script-src 'self' 'wasm-unsafe-eval' https://unpkg.com/maplibre-gl@6.16.0/;")))
                    .andExpect(header().string("Content-Security-Policy", containsString(
                            "img-src 'self' data: blob: https://*.r2.cloudflarestorage.com;")))
                    .andExpect(header().string("Cross-Origin-Opener-Policy", "same-origin"))
                    .andExpect(header().string("Permissions-Policy", containsString("camera=()")))
                    .andExpect(header().string("X-Content-Type-Options", "nosniff"));
        }
    }

    @Test void policyOriginsCannotRewriteThePolicy() {
        assertThat(SecurityHeaders.contentSecurityPolicy("https://a.example.test, https://b.example.test:8443", ""))
                .contains("img-src 'self' data: blob: https://a.example.test https://b.example.test:8443;");
        for (String value : List.of("http://a.example.test", "https://*", "*", "https://a.test; script-src *",
                "https://a.test 'unsafe-inline'", "https://a.test/path")) {
            org.junit.jupiter.api.Assertions.assertThrows(IllegalArgumentException.class,
                    () -> SecurityHeaders.contentSecurityPolicy(value, ""));
        }
    }

    @Test void loginUsesPkceAndFixedRedirect() throws Exception {
        mvc.perform(get("/oauth2/authorization/control")).andExpect(status().is3xxRedirection())
                .andExpect(header().string("Location", containsString("client_id=zangar-control-web")))
                .andExpect(header().string("Location", containsString("code_challenge_method=S256")))
                .andExpect(header().string("Location", containsString("control.test")));
        assertThat(org.junit.jupiter.api.Assertions.assertThrows(IllegalArgumentException.class,
                () -> ControlWeb.https("https://example.test/path", true))).isNotNull();
    }

    private Jwt access(String role, List<String> audiences) {
        return Jwt.withTokenValue("test-access").header("alg", "RS256").subject("operator").claim("typ", "Bearer")
                .claim("roles", List.of(role)).claim("azp", "zangar-control-web").audience(audiences)
                .expiresAt(Instant.now().plusSeconds(300)).build();
    }

    @Test void sessionAndForwardingRejectInvalidAccessTokens() throws Exception {
        var audiences = List.of("zangar-api", "zangar-control-api");
        Jwt expired = Jwt.withTokenValue("expired").header("alg", "RS256").subject("operator")
                .claim("typ", "Bearer").claim("roles", List.of("control")).audience(audiences)
                .claim("azp", "zangar-control-web").expiresAt(Instant.now().minusSeconds(60)).build();
        Jwt otherClient = Jwt.withTokenValue("other").header("alg", "RS256").subject("operator")
                .claim("typ", "Bearer").claim("roles", List.of("control")).audience(audiences)
                .claim("azp", "other-client").expiresAt(Instant.now().plusSeconds(300)).build();
        when(decoder.decode(anyString())).thenReturn(expired, otherClient).thenThrow(new JwtException("invalid"));
        assertDenied("/control/session");
        assertDenied("/api/v1/control/orders");
        assertDenied("/control/session");
    }

    private void assertDenied(String path) throws Exception {
        mvc.perform(get(path).with(oidcLogin()).with(oauth2Client("control").principalName("operator")))
                .andExpect(status().isForbidden()).andExpect(header().doesNotExist("X-CSRF-TOKEN"));
    }

    @Test void rejectsIdTokensAndSubjectMismatch() throws Exception {
        var audiences = List.of("zangar-api", "zangar-control-api");
        when(decoder.decode(anyString())).thenReturn(
                Jwt.withTokenValue("test-id").header("alg", "RS256").subject("operator").claim("typ", "ID")
                        .claim("roles", List.of("control")).claim("azp", "zangar-control-web").audience(audiences)
                        .expiresAt(Instant.now().plusSeconds(300)).build(), access("control", audiences));
        for (String principal : List.of("operator", "different")) {
            mvc.perform(get("/control/session").with(oidcLogin()).with(oauth2Client("control").principalName(principal)))
                    .andExpect(status().isForbidden()).andExpect(header().doesNotExist("X-CSRF-TOKEN"));
        }
    }

    @Test void sessionRequiresRoleAndBothAudiencesAndOnlyExposesCsrf() throws Exception {
        List<String> audiences = List.of("zangar-api", "zangar-control-api");
        when(decoder.decode(anyString())).thenReturn(access("consumer", audiences),
                access("control", List.of("zangar-api")), access("control", audiences));
        for (int i=0; i<2; i++) {
            mvc.perform(get("/control/session").with(oidcLogin()).with(oauth2Client("control").principalName("operator")))
                    .andExpect(status().isForbidden());
        }
        mvc.perform(get("/control/session").with(oidcLogin()).with(oauth2Client("control").principalName("operator")))
                .andExpect(status().isOk()).andExpect(header().exists("X-CSRF-TOKEN"))
                .andExpect(content().string(""));
    }
}
