package com.zangar.control;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.doReturn;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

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
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/** The second upstream must be no weaker than the first: same session, same CSRF, same token checks. */
@SpringBootTest(properties = {"control.issuer=https://identity.test/realms/dev", "control.origin=https://control.test",
        "control.backend=https://home.test", "control.beauty-backend=https://beauty.test", "control.secret=test-only"})
@AutoConfigureMockMvc
class BeautyGatewayTest {
    @Autowired MockMvc mvc;
    @MockitoBean JwtDecoder decoder;
    @MockitoBean HttpClient upstream;

    @BeforeEach
    void operator() {
        token(List.of("zangar-api", "zangar-control-api"));
    }

    private void token(List<String> audiences) {
        when(decoder.decode(anyString())).thenReturn(Jwt.withTokenValue("access").header("alg", "RS256")
                .subject("operator").claim("typ", "Bearer").claim("roles", List.of("control"))
                .claim("azp", "zangar-control-web").audience(audiences)
                .expiresAt(Instant.now().plusSeconds(300)).build());
    }

    private void answers(int status) throws IOException, InterruptedException {
        HttpResponse<byte[]> response = mock();
        when(response.statusCode()).thenReturn(status);
        when(response.body()).thenReturn("{}".getBytes(StandardCharsets.UTF_8));
        doReturn(response).when(upstream).send(any(), any());
    }

    private static MockHttpServletRequestBuilder signedIn(MockHttpServletRequestBuilder request) {
        return request.with(oidcLogin()).with(oauth2Client("control").principalName("operator"));
    }

    private HttpRequest sent() throws IOException, InterruptedException {
        var captor = ArgumentCaptor.forClass(HttpRequest.class);
        verify(upstream).send(captor.capture(), any());
        return captor.getValue();
    }

    private void nothingSent() throws IOException, InterruptedException {
        verify(upstream, never()).send(any(), any());
    }

    @Test void anonymousIsRefusedWithoutReachingBeauty() throws Exception {
        mvc.perform(get("/beauty/api/v1/control/partners")).andExpect(status().isUnauthorized());
        mvc.perform(get("/beauty/api/v1/catalog/categories")).andExpect(status().isUnauthorized());
        mvc.perform(get("/beauty/anything")).andExpect(status().isUnauthorized());
        nothingSent();
    }

    @Test void writesNeedTheCsrfToken() throws Exception {
        String suspend = "/beauty/api/v1/control/partners/1/suspend";
        mvc.perform(signedIn(post(suspend))).andExpect(status().isForbidden());
        mvc.perform(signedIn(put("/beauty/api/v1/control/reviews/1/publication"))).andExpect(status().isForbidden());
        mvc.perform(signedIn(post(suspend).with(csrf().useInvalidToken()))).andExpect(status().isForbidden());
        nothingSent();
    }

    @Test void anUnfitTokenIsRefused() throws Exception {
        token(List.of("zangar-api"));
        mvc.perform(signedIn(get("/beauty/api/v1/control/partners"))).andExpect(status().isForbidden());
        nothingSent();
    }

    @Test void readsGoToBeautyWithoutThePrefixAndWithTheOperatorsToken() throws Exception {
        answers(200);
        mvc.perform(signedIn(get("/beauty/api/v1/control/partners?page=1&size=20")
                        .header("Cookie", "__Host-control=secret").header("Authorization", "Bearer forged")))
                .andExpect(status().isOk()).andExpect(header().string("Cache-Control", "no-store"));
        HttpRequest request = sent();
        assertThat(request.uri()).hasToString("https://beauty.test/api/v1/control/partners?page=1&size=20");
        assertThat(request.headers().allValues("Authorization")).singleElement().asString()
                .startsWith("Bearer ").doesNotContain("forged");
        assertThat(request.headers().firstValue("Cookie")).isEmpty();
    }

    @Test void writesWithCsrfAreForwarded() throws Exception {
        answers(204);
        mvc.perform(signedIn(post("/beauty/api/v1/control/specialists/1/suspend").with(csrf())
                        .contentType("application/json").content("{\"reason\":\"x\"}")))
                .andExpect(status().isNoContent());
        assertThat(sent().uri()).hasToString("https://beauty.test/api/v1/control/specialists/1/suspend");
    }

    @Test void homeServicesPathsStayOnHomeServices() throws Exception {
        answers(200);
        mvc.perform(signedIn(get("/api/v1/control/partners"))).andExpect(status().isOk());
        assertThat(sent().uri()).hasToString("https://home.test/api/v1/control/partners");
    }

    @Test void onlyControlAndCategoryPathsExistOnBeauty() throws Exception {
        for (String path : List.of("/beauty/api/v1/partner/me", "/beauty/api/v1/me/notifications",
                "/beauty/api/v1/catalog/services", "/beauty/api/v1/consumer/appointments")) {
            mvc.perform(signedIn(get(path))).andExpect(status().isNotFound());
        }
        mvc.perform(signedIn(get("/beauty/api/v1/control/a.b"))).andExpect(status().isBadRequest());
        nothingSent();
    }

    @Test void aRefusedTokenUpstreamDoesNotEndTheConsoleSession() throws Exception {
        answers(401);
        mvc.perform(signedIn(get("/beauty/api/v1/control/me"))).andExpect(status().isBadGateway());
    }

    @Test void upstreamRedirectsAreNotPassedOn() throws Exception {
        answers(302);
        mvc.perform(signedIn(get("/beauty/api/v1/control/me"))).andExpect(status().isBadGateway());
    }

    @Test void anOutageIsReportedAsBadGateway() throws Exception {
        doThrow(new IOException("down")).when(upstream).send(any(), any());
        mvc.perform(signedIn(get("/beauty/api/v1/control/me"))).andExpect(status().isBadGateway());
    }
}
