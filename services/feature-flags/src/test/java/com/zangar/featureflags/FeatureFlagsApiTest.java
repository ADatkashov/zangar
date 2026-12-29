package com.zangar.featureflags;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.ObjectMapper;

/** Evaluation, control audience/role matrix and audited toggles against real PostgreSQL. */
@SpringBootTest
@AutoConfigureMockMvc
class FeatureFlagsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final ObjectMapper JSON = new ObjectMapper();

    @BeforeEach
    void seed() {
        jdbc.sql("DELETE FROM feature_flag_audit").update();
        jdbc.sql("DELETE FROM feature_flag").update();
        jdbc.sql("INSERT INTO feature_flag (flag_key, enabled, updated_by) VALUES ('beauty.partner_cabinet', true, 'system')").update();
    }

    static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    static JwtRequestPostProcessor controlWithoutAudience() {
        return jwt().jwt(j -> j.subject("ctl-1")).authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    @Test
    void seededFlagEvaluatesEnabledForAnyRole() throws Exception {
        mvc.perform(get("/api/v1/feature-flags/beauty.partner_cabinet").with(as("u1", "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.key").value("beauty.partner_cabinet"))
                .andExpect(jsonPath("$.enabled").value(true));
        mvc.perform(get("/api/v1/feature-flags/beauty.partner_cabinet").with(as("b1", "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.enabled").value(true));
    }

    @Test
    void unknownKeyIsDisabledFailClosed() throws Exception {
        mvc.perform(get("/api/v1/feature-flags/no.such_flag").with(as("u1", "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.key").value("no.such_flag"))
                .andExpect(jsonPath("$.enabled").value(false));
    }

    @Test
    void consumerTokenCannotReadMetricsOrOtherActuatorPaths() throws Exception {
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get("/actuator/prometheus")
                        .with(as("consumer", "consumer")))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isForbidden());
        mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get("/actuator/env")
                        .with(as("monitor", "metrics-reader")))
                .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.status().isForbidden());
    }

    @Test
    void anonymousIsUnauthorized() throws Exception {
        mvc.perform(get("/api/v1/feature-flags/beauty.partner_cabinet"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.code").value("unauthorized"));
        mvc.perform(get("/api/v1/control/feature-flags"))
                .andExpect(status().isUnauthorized());
    }

    @Test
    void controlListRequiresRoleAndAudience() throws Exception {
        mvc.perform(get("/api/v1/control/feature-flags").with(as("b1", "business")))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/feature-flags").with(controlWithoutAudience()))
                .andExpect(status().isForbidden());
        var body = JSON.readTree(mvc.perform(get("/api/v1/control/feature-flags").with(control()))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        assertThat(body).hasSize(1);
        assertThat(body.get(0).get("key").asString()).isEqualTo("beauty.partner_cabinet");
        assertThat(body.get(0).get("enabled").asBoolean()).isTrue();
        assertThat(body.get(0).get("updatedBy").asString()).isEqualTo("system");
    }

    @Test
    void toggleIsAuditedAndChangesEvaluation() throws Exception {
        mvc.perform(put("/api/v1/control/feature-flags/beauty.partner_cabinet").with(control())
                        .contentType("application/json").content("{\"enabled\":false}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.key").value("beauty.partner_cabinet"))
                .andExpect(jsonPath("$.enabled").value(false))
                .andExpect(jsonPath("$.updatedBy").value("ctl-1"));
        mvc.perform(get("/api/v1/feature-flags/beauty.partner_cabinet").with(as("u1", "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.enabled").value(false));

        var audit = jdbc.sql("SELECT enabled, previous_enabled, actor_subject FROM feature_flag_audit ORDER BY created_at")
                .query((rs, n) -> rs.getBoolean(1) + "/" + rs.getBoolean(2) + "/" + rs.getString(3)).list();
        assertThat(audit).containsExactly("false/true/ctl-1");

        mvc.perform(put("/api/v1/control/feature-flags/beauty.partner_cabinet").with(control())
                        .contentType("application/json").content("{\"enabled\":true}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.enabled").value(true));
        var audit2 = jdbc.sql("SELECT enabled, previous_enabled FROM feature_flag_audit ORDER BY created_at")
                .query((rs, n) -> rs.getBoolean(1) + "/" + rs.getBoolean(2)).list();
        assertThat(audit2).containsExactly("false/true", "true/false");
    }

    @Test
    void toggleCreatesNewKeyWithNullPrevious() throws Exception {
        mvc.perform(put("/api/v1/control/feature-flags/beauty.new_flag").with(control())
                        .contentType("application/json").content("{\"enabled\":true}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.key").value("beauty.new_flag"))
                .andExpect(jsonPath("$.enabled").value(true));
        var previous = jdbc.sql("SELECT previous_enabled FROM feature_flag_audit WHERE flag_key = 'beauty.new_flag'")
                .query((rs, n) -> (Boolean) rs.getObject(1)).list();
        assertThat(previous).hasSize(1);
        assertThat(previous.get(0)).isNull();
    }

    @Test
    void businessCannotToggle() throws Exception {
        mvc.perform(put("/api/v1/control/feature-flags/beauty.partner_cabinet").with(as("b1", "business"))
                        .contentType("application/json").content("{\"enabled\":false}"))
                .andExpect(status().isForbidden());
    }

    @Test
    void invalidKeyAndMissingEnabledAreValidationErrors() throws Exception {
        mvc.perform(put("/api/v1/control/feature-flags/Beauty.Bad").with(control())
                        .contentType("application/json").content("{\"enabled\":true}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));
        mvc.perform(put("/api/v1/control/feature-flags/beauty.partner_cabinet").with(control())
                        .contentType("application/json").content("{}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));
    }
}
