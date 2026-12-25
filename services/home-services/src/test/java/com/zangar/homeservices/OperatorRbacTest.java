package com.zangar.homeservices;

import com.zangar.homeservices.operators.domain.OperatorPermission;
import com.zangar.homeservices.operators.domain.OperatorRole;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** ADR-016 core: role matrix, bootstrap recovery, immediate effect of deactivation, append-only audit log. */
@SpringBootTest
@AutoConfigureMockMvc
class OperatorRbacTest extends IntegrationBase {
    static final String BOOT = "boot-" + BookingApiTest.uid();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.control.bootstrap-super-admins", () -> BOOT + " , other-boot");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    static RequestPostProcessor operator(String subject) {
        return jwt().jwt(j -> j.subject(subject).audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    void assign(String subject, String role, boolean active) {
        jdbc.sql("""
                INSERT INTO control_operator (subject, display_name, role, active, invited_by, deactivated_at)
                VALUES (:s, 'Test Operator', :r, :a, 'seed', CASE WHEN :a THEN NULL ELSE clock_timestamp() END)
                """).param("s", subject).param("r", role).param("a", active).update();
    }

    @Test void roleMatrixIsLeastPrivilege() {
        assertThat(OperatorRole.SUPER_ADMIN.permissions()).containsExactlyInAnyOrder(OperatorPermission.values());
        for (OperatorRole role : OperatorRole.values()) {
            if (role != OperatorRole.SUPER_ADMIN) {
                assertThat(role.allows(OperatorPermission.ADMINS_MANAGE)).as(role + " manages admins").isFalse();
                assertThat(role.allows(OperatorPermission.AUDIT_READ)).as(role + " reads audit").isFalse();
            }
        }
        assertThat(OperatorRole.SUPPORT.allows(OperatorPermission.CLIENTS_BLOCK)).isTrue();
        assertThat(OperatorRole.FINANCE.allows(OperatorPermission.CLIENTS_BLOCK)).isFalse();
        assertThat(OperatorRole.ANALYST.allows(OperatorPermission.DISPUTES_RESOLVE)).isFalse();
        assertThat(OperatorRole.fromCode("support")).contains(OperatorRole.SUPPORT);
        assertThat(OperatorRole.fromCode("root")).isEmpty();
    }

    @Test void meReportsBootstrapSuperAdmin() throws Exception {
        mvc.perform(get("/api/v1/control/me").with(operator(BOOT))).andExpect(status().isOk())
                .andExpect(jsonPath("$.role").value("super_admin")).andExpect(jsonPath("$.bootstrap").value(true))
                .andExpect(jsonPath("$.permissions.length()").value(OperatorPermission.values().length));
    }

    @Test void meReportsAssignedRoleAndNothingForUnassigned() throws Exception {
        String support = "sup-" + BookingApiTest.uid();
        assign(support, "support", true);
        mvc.perform(get("/api/v1/control/me").with(operator(support))).andExpect(status().isOk())
                .andExpect(jsonPath("$.role").value("support")).andExpect(jsonPath("$.bootstrap").value(false))
                .andExpect(jsonPath("$.permissions[?(@=='CLIENTS_BLOCK')]").isNotEmpty())
                .andExpect(jsonPath("$.permissions[?(@=='ADMINS_MANAGE')]").isEmpty());
        mvc.perform(get("/api/v1/control/me").with(operator("nobody-" + BookingApiTest.uid()))).andExpect(status().isOk())
                .andExpect(jsonPath("$.role").doesNotExist()).andExpect(jsonPath("$.permissions").isEmpty());
    }

    @Test void deactivationAppliesOnTheNextRequest() throws Exception {
        String s = "fin-" + BookingApiTest.uid();
        assign(s, "finance", true);
        mvc.perform(get("/api/v1/control/me").with(operator(s))).andExpect(jsonPath("$.role").value("finance"));
        jdbc.sql("UPDATE control_operator SET active = false, deactivated_at = clock_timestamp() WHERE subject = :s").param("s", s).update();
        mvc.perform(get("/api/v1/control/me").with(operator(s))).andExpect(jsonPath("$.role").doesNotExist());
    }

    @Test void meRequiresControlRoleAndAudience() throws Exception {
        mvc.perform(get("/api/v1/control/me").with(BookingApiTest.as("c-1", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/me").with(jwt().jwt(j -> j.subject(BOOT).audience(List.of("zangar-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control")))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/me")).andExpect(status().isUnauthorized());
    }

    @Test void auditLogIsAppendOnlyAndRejectsPersonalTargetTypes() {
        jdbc.sql("INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id) VALUES ('a', 'super_admin', 'operator.invited', 'operator', 'x')").update();
        assertThatThrownBy(() -> jdbc.sql("UPDATE control_audit_log SET reason = 'x'").update()).hasMessageContaining("append-only");
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM control_audit_log").update()).hasMessageContaining("append-only");
        assertThatThrownBy(() -> jdbc.sql("TRUNCATE control_audit_log").update()).hasMessageContaining("append-only");
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id) VALUES ('a', 'x', 'Bad Action', 'operator', 'x')").update())
                .isInstanceOf(org.springframework.dao.DataIntegrityViolationException.class);
    }

    @Test void operatorTableRejectsUnknownRolesAndInconsistentState() {
        assertThatThrownBy(() -> assign("bad-" + BookingApiTest.uid(), "root", true))
                .isInstanceOf(org.springframework.dao.DataIntegrityViolationException.class);
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO control_operator (subject, display_name, role, active, invited_by) VALUES ('z-" + BookingApiTest.uid() + "', 'n', 'support', false, 'x')").update())
                .isInstanceOf(org.springframework.dao.DataIntegrityViolationException.class);
    }
}
