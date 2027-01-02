package com.zangar.beauty;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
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
@org.springframework.boot.micrometer.metrics.test.autoconfigure.AutoConfigureMetrics(export = true)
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
        mvc.perform(get("/api/v1/catalog/categories"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"))
                .andExpect(jsonPath("$.correlationId").isNotEmpty())
                .andExpect(header().exists("X-Correlation-Id"));
    }

    @Test void garbageBearerTokenIs401() throws Exception {
        mvc.perform(get("/api/v1/catalog/categories").header("Authorization", "Bearer not-a-jwt"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"));
    }

    @Test void authenticatedWithoutRoleIs403() throws Exception {
        mvc.perform(get("/api/v1/partner/services").with(jwt().jwt(j -> j.subject("u1"))))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("forbidden"));
    }

    @Test void controlRoleWithoutControlAudienceIs403() throws Exception {
        mvc.perform(get("/api/v1/control/partners")
                        .with(jwt().jwt(j -> j.subject("ctl-1")).authorities(new SimpleGrantedAuthority("ROLE_control"))))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("forbidden"));
    }

    @Test void controlRoleWithControlAudienceIs200() throws Exception {
        mvc.perform(get("/api/v1/control/partners")
                        .with(jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                                .authorities(new SimpleGrantedAuthority("ROLE_control"))))
                .andExpect(status().isOk());
    }

    @Test void consumerCanReadSeededCategories() throws Exception {
        mvc.perform(get("/api/v1/catalog/categories?lang=en")
                        .with(jwt().jwt(j -> j.subject("consumer-1")).authorities(new SimpleGrantedAuthority("ROLE_consumer"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].code").value("barber"))
                .andExpect(jsonPath("$[0].title").value("Barbershop"));
    }

    @Test void inboundCorrelationIdIsEchoedAndMalformedIsReplaced() throws Exception {
        mvc.perform(get("/actuator/health").header("X-Correlation-Id", "abc12345-ok"))
                .andExpect(header().string("X-Correlation-Id", "abc12345-ok"));
        mvc.perform(get("/actuator/health").header("X-Correlation-Id", "bad id\twith space"))
                .andExpect(header().string("X-Correlation-Id", org.hamcrest.Matchers.not("bad id\twith space")));
    }

    @Test void openApiDocumentIsServed() throws Exception {
        mvc.perform(get("/v3/api-docs")).andExpect(status().isOk()).andExpect(jsonPath("$.openapi").exists());
    }

    @Test void ordinaryAuthenticatedUsersCannotScrape() throws Exception {
        for (String role : java.util.List.of("consumer", "business", "control", "pro")) {
            mvc.perform(get("/actuator/prometheus").with(jwt().authorities(new SimpleGrantedAuthority("ROLE_" + role))))
                    .andExpect(status().isForbidden());
        }
    }

    @Test void dedicatedMetricsRoleCanReadJvmMetrics() throws Exception {
        mvc.perform(get("/actuator/prometheus").with(jwt().authorities(new SimpleGrantedAuthority("ROLE_metrics-reader"))))
                .andExpect(status().isOk())
                .andExpect(content().string(org.hamcrest.Matchers.containsString("jvm_memory_used_bytes")));
    }

    @Test void prometheusEndpointRequiresAuthentication() throws Exception {
        mvc.perform(get("/actuator/prometheus")).andExpect(status().isUnauthorized());
    }
}
