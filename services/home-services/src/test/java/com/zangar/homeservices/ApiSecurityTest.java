package com.zangar.homeservices;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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
        // Personal endpoints stay authenticated in guest mode; the public catalog reads are covered by GuestPublicApiTest.
        mvc.perform(get("/api/v1/me/favorites"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"))
                .andExpect(jsonPath("$.correlationId").isNotEmpty())
                .andExpect(header().exists("X-Correlation-Id"));
    }

    @Test void garbageBearerTokenIs401() throws Exception {
        mvc.perform(get("/api/v1/services").header("Authorization", "Bearer not-a-jwt"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"));
    }

    @Test void authenticatedWithoutRoleIs403() throws Exception {
        mvc.perform(get("/api/v1/me/favorites").with(jwt().jwt(j -> j.subject("u1"))))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("forbidden"));
    }

    @Test void roleMatrixIsEnforcedPerAudience() throws Exception {
        var consumer = jwt().authorities(new SimpleGrantedAuthority("ROLE_consumer"));
        var business = jwt().authorities(new SimpleGrantedAuthority("ROLE_business"));
        mvc.perform(get("/api/v1/partner/services").with(consumer)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/me/favorites").with(business)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/booking-requests").with(business)).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/partners").with(business).contentType("application/json")
                .content("{\"name\":\"x\",\"memberSubject\":\"y\"}")).andExpect(status().isForbidden());
    }

    private static final String PARTNER_BODY = "{\"name\":\"Ctl test\",\"memberSubject\":\"ctl-sub-%s\"}";

    private org.springframework.test.web.servlet.ResultActions control(java.util.List<String> aud, String... roles) throws Exception {
        var auth = java.util.Arrays.stream(roles).map(r -> new SimpleGrantedAuthority("ROLE_" + r)).toArray(SimpleGrantedAuthority[]::new);
        return mvc.perform(post("/api/v1/control/partners").with(jwt().jwt(j -> j.subject("ctl").audience(aud)).authorities(auth))
                .contentType("application/json").content(PARTNER_BODY.formatted(java.util.UUID.randomUUID())));
    }

    @Test void controlWithRoleAndControlAudienceIsAccepted() throws Exception {
        control(java.util.List.of("zangar-api", "zangar-control-api"), "control").andExpect(status().isCreated());
    }

    @Test void controlRoleWithoutControlAudienceIsRefused() throws Exception {
        control(java.util.List.of("zangar-api"), "control").andExpect(status().isForbidden());
        control(java.util.List.of(), "control").andExpect(status().isForbidden());
    }

    @Test void controlAudienceWithoutControlRoleIsRefused() throws Exception {
        control(java.util.List.of("zangar-api", "zangar-control-api"), "business").andExpect(status().isForbidden());
        control(java.util.List.of("zangar-api", "zangar-control-api"), "consumer").andExpect(status().isForbidden());
        control(java.util.List.of("zangar-api", "zangar-control-api")).andExpect(status().isForbidden());
    }

    @Test void controlEndpointWithoutTokenIs401() throws Exception {
        mvc.perform(post("/api/v1/control/partners").contentType("application/json").content(PARTNER_BODY.formatted("x")))
                .andExpect(status().isUnauthorized());
    }

    @Test void consumerRoleIsAccepted() throws Exception {
        mvc.perform(get("/api/v1/services").with(jwt().authorities(new SimpleGrantedAuthority("ROLE_consumer"))))
                .andExpect(status().isOk());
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
