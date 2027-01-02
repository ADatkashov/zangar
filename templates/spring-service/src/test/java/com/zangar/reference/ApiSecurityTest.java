package com.zangar.reference;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

@SpringBootTest
@AutoConfigureMockMvc
class ApiSecurityTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    @Test void healthProbesArePublicAndUp() throws Exception {
        mvc.perform(get("/actuator/health/liveness")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("UP"));
        mvc.perform(get("/actuator/health/readiness")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("UP"));
        mvc.perform(get("/actuator/health")).andExpect(status().isOk());
    }

    @Test void unauthenticatedIs401WithUnifiedError() throws Exception {
        mvc.perform(get("/api/v1/whoami"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"))
                .andExpect(jsonPath("$.correlationId").isNotEmpty())
                .andExpect(header().exists("X-Correlation-Id"));
    }

    @Test void garbageBearerTokenIs401() throws Exception {
        mvc.perform(get("/api/v1/whoami").header("Authorization", "Bearer not-a-jwt"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"));
    }

    @Test void authenticatedWithoutRoleIs403() throws Exception {
        mvc.perform(get("/api/v1/admin/ping").with(jwt().jwt(j -> j.subject("u1"))))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("forbidden"));
    }

    @Test void adminRoleIs200() throws Exception {
        mvc.perform(get("/api/v1/admin/ping")
                        .with(jwt().authorities(new SimpleGrantedAuthority("ROLE_control"))))
                .andExpect(status().isOk());
    }

    @Test void whoamiReturnsSubject() throws Exception {
        mvc.perform(get("/api/v1/whoami").with(jwt().jwt(j -> j.subject("u1"))))
                .andExpect(status().isOk()).andExpect(jsonPath("$.subject").value("u1"));
    }

    @Test void inboundCorrelationIdIsEchoedAndMalformedIsReplaced() throws Exception {
        mvc.perform(get("/actuator/health").header("X-Correlation-Id", "abc12345-ok"))
                .andExpect(header().string("X-Correlation-Id", "abc12345-ok"));
        mvc.perform(get("/actuator/health").header("X-Correlation-Id", "bad id\twith space"))
                .andExpect(header().string("X-Correlation-Id", org.hamcrest.Matchers.not("bad id\twith space")));
    }

    @Test void openApiDocumentIsNotPublicUnlessSwitchedOn() throws Exception {
        mvc.perform(get("/v3/api-docs")).andExpect(status().isUnauthorized());
        mvc.perform(get("/v3/api-docs").with(jwt().jwt(j -> j.subject("u1"))))
                .andExpect(status().isOk()).andExpect(jsonPath("$.openapi").exists());
    }

    @Test void metricsNeedTheMetricsRoleAndOtherActuatorPathsAreClosed() throws Exception {
        mvc.perform(get("/actuator/prometheus").with(jwt().jwt(j -> j.subject("u1")))).andExpect(status().isForbidden());
        mvc.perform(get("/actuator/env").with(jwt().authorities(new SimpleGrantedAuthority("ROLE_metrics-reader"))))
                .andExpect(status().isForbidden());
    }

    @Test void prometheusEndpointRequiresAuthentication() throws Exception {
        mvc.perform(get("/actuator/prometheus")).andExpect(status().isUnauthorized());
    }
}
