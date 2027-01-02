package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import tools.jackson.databind.JsonNode;

/** ADR-016 in Beauty: who may do what in Control, operator management and the audit log. */
class ControlOperatorApiTest extends BookingTestBase {
    @BeforeEach
    void operators() {
        jdbc.sql("DELETE FROM control_operator").update();
    }

    private static JwtRequestPostProcessor operator(String subject) {
        return jwt().jwt(j -> j.subject(subject).audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private void invite(String subject, String role) throws Exception {
        ok(post("/api/v1/control/admins").with(control()).contentType("application/json")
                .content("{\"subject\":\"" + subject + "\",\"displayName\":\"Op\",\"role\":\"" + role + "\"}"));
    }

    @Test
    void controlRoleAloneGrantsNothing() throws Exception {
        for (String path : List.of("partners", "appointments", "reviews", "summary", "admins", "audit-log")) {
            mvc.perform(get("/api/v1/control/" + path).with(operator("stranger"))).andExpect(status().isForbidden());
        }
        mvc.perform(post("/api/v1/control/partners").with(operator("stranger")).contentType("application/json")
                        .content("{\"name\":\"S\",\"city\":\"almaty\",\"memberSubject\":\"m-1\"}"))
                .andExpect(status().isForbidden());
        assertThat(jdbc.sql("SELECT count(*) FROM partner").query(Long.class).single()).isZero();
        mvc.perform(get("/api/v1/control/me").with(operator("stranger")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").doesNotExist())
                .andExpect(jsonPath("$.permissions").isEmpty());
    }

    @Test
    void permissionsFollowTheAssignedRole() throws Exception {
        invite("sup", "support");
        invite("cat", "catalog");
        invite("ana", "analyst");
        mvc.perform(get("/api/v1/control/partners").with(operator("sup"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/control/summary").with(operator("sup"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/summary").with(operator("ana"))).andExpect(status().isOk());
        String partner = "{\"name\":\"S\",\"city\":\"almaty\",\"memberSubject\":\"m-2\"}";
        mvc.perform(post("/api/v1/control/partners").with(operator("sup")).contentType("application/json").content(partner))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/partners").with(operator("cat")).contentType("application/json").content(partner))
                .andExpect(status().isCreated());
        mvc.perform(get("/api/v1/control/admins").with(operator("cat"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/audit-log").with(operator("cat"))).andExpect(status().isForbidden());
        // An assignment without the realm role or the Control audience opens nothing.
        mvc.perform(get("/api/v1/control/partners").with(as("sup", "business"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/partners").with(jwt().jwt(j -> j.subject("sup"))
                .authorities(new SimpleGrantedAuthority("ROLE_control")))).andExpect(status().isForbidden());
    }

    @Test
    void operatorLifecycleTakesEffectAtOnceAndIsAudited() throws Exception {
        String subject = "op-" + UUID.randomUUID();
        invite(subject, "catalog");
        ok(put("/api/v1/control/admins/" + subject + "/role").with(control()).contentType("application/json")
                .content("{\"role\":\"analyst\",\"reason\":\"moved\"}"));
        ok(post("/api/v1/control/admins/" + subject + "/deactivate").with(control()));
        ok(post("/api/v1/control/admins/" + subject + "/deactivate").with(control())); // no second audit row
        mvc.perform(get("/api/v1/control/partners").with(operator(subject))).andExpect(status().isForbidden());
        ok(post("/api/v1/control/admins/" + subject + "/activate").with(control()));
        mvc.perform(get("/api/v1/control/partners").with(operator(subject))).andExpect(status().isOk());

        JsonNode log = ok(get("/api/v1/control/audit-log?targetType=operator&targetId=" + subject).with(control()));
        assertThat(log.get("total").asInt()).isEqualTo(4);
        assertThat(log.get("items").findValuesAsString("action")).containsExactly(
                "operator.activated", "operator.deactivated", "operator.role_changed", "operator.invited");
        assertThat(log.get("items").get(2).get("reason").asString()).isEqualTo("moved");
        assertThat(log.get("items").get(2).get("before").get("role").asString()).isEqualTo("catalog");
        assertThat(ok(get("/api/v1/control/audit-log?action=operator.invited&targetId=" + subject + "&size=1")
                .with(control())).get("hasNext").asBoolean()).isFalse();
    }

    @Test
    void safeguardsOfOperatorManagement() throws Exception {
        invite("root", "super_admin");
        mvc.perform(post("/api/v1/control/admins/root/deactivate").with(operator("root")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("self_change_forbidden"));
        mvc.perform(post("/api/v1/control/admins/ctl-1/deactivate").with(operator("root")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("bootstrap_subject"));
        mvc.perform(post("/api/v1/control/admins").with(control()).contentType("application/json")
                        .content("{\"subject\":\"root\",\"displayName\":\"x\",\"role\":\"support\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("operator_exists"));
        mvc.perform(post("/api/v1/control/admins").with(control()).contentType("application/json")
                        .content("{\"subject\":\"x\",\"displayName\":\"x\",\"role\":\"owner\"}"))
                .andExpect(status().isUnprocessableContent()).andExpect(jsonPath("$.code").value("unknown_role"));
        mvc.perform(post("/api/v1/control/admins/nobody/activate").with(control())).andExpect(status().isNotFound());
        JsonNode page = ok(get("/api/v1/control/admins").with(control()));
        assertThat(page.get("bootstrapSubjects").get(0).asString()).isEqualTo("ctl-1");
    }

    @Test
    void auditLogCannotBeRewritten() throws Exception {
        invite("kept", "support");
        for (String sql : List.of("UPDATE control_audit_log SET reason = 'x'", "DELETE FROM control_audit_log",
                "TRUNCATE control_audit_log")) {
            assertThatThrownBy(() -> jdbc.sql(sql).update()).hasMessageContaining("append-only");
        }
    }
}
