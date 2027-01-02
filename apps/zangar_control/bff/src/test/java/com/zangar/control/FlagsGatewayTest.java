package com.zangar.control;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.io.IOException;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** The flags upstream is switching platform features, so it is held to the same session, CSRF and token checks. */
@SpringBootTest(properties = {"control.issuer=https://identity.test/realms/dev", "control.origin=https://control.test",
        "control.backend=https://home.test", "control.flags-backend=https://flags.test", "control.secret=test-only"})
@AutoConfigureMockMvc
class FlagsGatewayTest {
    private static final String LIST = "/flags/api/v1/control/feature-flags";
    private static final String FLAG = LIST + "/beauty.enabled";

    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;
    @MockitoBean HttpClient upstream;

    @BeforeEach
    void operator() {
        when(decoder.decode(anyString())).thenReturn(Jwt.withTokenValue("access").header("alg", "RS256")
                .subject("operator").claim("typ", "Bearer").claim("roles", List.of("control"))
                .claim("azp", "zangar-control-web").audience(List.of("zangar-api", "zangar-control-api"))
                .expiresAt(Instant.now().plusSeconds(300)).build());
    }

    private static MockHttpServletRequestBuilder signedIn(MockHttpServletRequestBuilder request) {
        return request.with(oidcLogin()).with(oauth2Client("control").principalName("operator"));
    }

    private HttpRequest answeredAndSent(int status, MockHttpServletRequestBuilder request, int expected)
            throws Exception {
        HttpResponse<byte[]> response = mock();
        when(response.statusCode()).thenReturn(status);
        when(response.body()).thenReturn("{}".getBytes(StandardCharsets.UTF_8));
        doReturn(response).when(upstream).send(any(), any());
        mvc.perform(request).andExpect(status().is(expected));
        var captor = ArgumentCaptor.forClass(HttpRequest.class);
        verify(upstream).send(captor.capture(), any());
        return captor.getValue();
    }

    private void nothingSent() throws IOException, InterruptedException {
        verify(upstream, never()).send(any(), any());
    }

    @Test void anonymousAndCsrfLessRequestsAreRefused() throws Exception {
        mvc.perform(get(LIST)).andExpect(status().isUnauthorized());
        mvc.perform(signedIn(put(FLAG).contentType(MediaType.APPLICATION_JSON).content("{\"enabled\":false}")))
                .andExpect(status().isForbidden());
        nothingSent();
    }

    @Test void onlyListingAndSwitchingFlagsIsForwarded() throws Exception {
        mvc.perform(signedIn(delete(FLAG).with(csrf()))).andExpect(status().is4xxClientError());
        mvc.perform(signedIn(get("/flags/api/v1/control/other"))).andExpect(status().isBadRequest());
        mvc.perform(signedIn(get(LIST + "/a/b"))).andExpect(status().isBadRequest());
        nothingSent();
    }

    @Test void aSwitchGoesToTheFlagServiceWithTheOperatorToken() throws Exception {
        HttpRequest sent = answeredAndSent(200, signedIn(put(FLAG).with(csrf())
                .contentType(MediaType.APPLICATION_JSON).content("{\"enabled\":false}")), 200);
        assertThat(sent.uri().toString()).isEqualTo("https://flags.test/api/v1/control/feature-flags/beauty.enabled");
        assertThat(sent.method()).isEqualTo("PUT");
        assertThat(sent.headers().firstValue("Authorization")).contains("Bearer access-token");
    }

    @Test void aRefusedTokenDoesNotEndTheConsoleSession() throws Exception {
        answeredAndSent(401, signedIn(get(LIST)), 502);
    }
}
