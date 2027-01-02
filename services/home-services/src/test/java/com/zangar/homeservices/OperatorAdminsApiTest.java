package com.zangar.homeservices;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Administrators section and audit log: RBAC (allowed/denied per role), validation, safeguards and audit rows. */
@SpringBootTest
@AutoConfigureMockMvc
class OperatorAdminsApiTest extends IntegrationBase {
    static final String BOOT = "admin-boot-" + BookingApiTest.uid();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.control.bootstrap-super-admins", () -> BOOT);
    }

    @Autowired MockMvc mvc;
    @Test void monitoringRequiresAuditPermission() throws Exception {
        String path = "/api/v1/control/monitoring";
        String support = "support-" + BookingApiTest.uid();
        seed(support, "support");
        mvc.perform(get(path)).andExpect(status().isUnauthorized());
        mvc.perform(get(path).with(as(support))).andExpect(status().isForbidden());
        mvc.perform(get(path).with(as(BOOT))).andExpect(status().isOk())
                .andExpect(jsonPath("$.configured").value(false));
    }
    @Autowired JdbcClient jdbc;

    static RequestPostProcessor as(String subject) { return OperatorRbacTest.operator(subject); }

    void seed(String subject, String role) {
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')")
                .param("s", subject).param("r", role).update();
    }

    String invite(String subject, String role) { return "{\"subject\":\"" + subject + "\",\"displayName\":\"Aigerim S.\",\"role\":\"" + role + "\"}"; }

    @Test void superAdminInvitesChangesDeactivatesAndEverythingIsAudited() throws Exception {
        String target = "op-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/admins").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON).content(invite(target, "support")))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.role").value("support")).andExpect(jsonPath("$.active").value(true))
                .andExpect(jsonPath("$.invitedBy").value(BOOT));
        mvc.perform(post("/api/v1/control/admins").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON).content(invite(target, "finance")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("operator_exists"));
        mvc.perform(put("/api/v1/control/admins/" + target + "/role").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"role\":\"finance\",\"reason\":\"moved to billing\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("finance"));
        mvc.perform(get("/api/v1/control/me").with(as(target))).andExpect(jsonPath("$.role").value("finance"));
        mvc.perform(post("/api/v1/control/admins/" + target + "/deactivate").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"reason\":\"left the team\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false)).andExpect(jsonPath("$.deactivatedAt").isNotEmpty());
        // idempotent: no second audit row
        mvc.perform(post("/api/v1/control/admins/" + target + "/deactivate").with(as(BOOT))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/control/me").with(as(target))).andExpect(jsonPath("$.role").doesNotExist());
        mvc.perform(post("/api/v1/control/admins/" + target + "/activate").with(as(BOOT))).andExpect(status().isOk())
                .andExpect(jsonPath("$.active").value(true)).andExpect(jsonPath("$.deactivatedAt").doesNotExist());

        mvc.perform(get("/api/v1/control/audit-log").param("targetType", "operator").param("targetId", target).with(as(BOOT)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(4))
                .andExpect(jsonPath("$.items[0].action").value("operator.activated"))
                .andExpect(jsonPath("$.items[1].action").value("operator.deactivated"))
                .andExpect(jsonPath("$.items[1].reason").value("left the team"))
                .andExpect(jsonPath("$.items[2].action").value("operator.role_changed"))
                .andExpect(jsonPath("$.items[2].before.role").value("support")).andExpect(jsonPath("$.items[2].after.role").value("finance"))
                .andExpect(jsonPath("$.items[3].action").value("operator.invited")).andExpect(jsonPath("$.items[3].actorSubject").value(BOOT))
                .andExpect(jsonPath("$.items[3].actorRole").value("super_admin"));
    }

    @Test void otherRolesAndUnassignedControlUsersAreDenied() throws Exception {
        String target = "op-" + BookingApiTest.uid();
        seed(target, "support");
        for (String role : new String[] {"support", "finance", "catalog", "analyst"}) {
            String s = role + "-" + BookingApiTest.uid();
            seed(s, role);
            denied(s, target);
        }
        denied("unassigned-" + BookingApiTest.uid(), target);
        mvc.perform(get("/api/v1/control/admins").with(BookingApiTest.as("c-1", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/admins")).andExpect(status().isUnauthorized());
    }

    void denied(String actor, String target) throws Exception {
        mvc.perform(get("/api/v1/control/admins").with(as(actor))).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/admins").with(as(actor)).contentType(MediaType.APPLICATION_JSON).content(invite("x-" + BookingApiTest.uid(), "analyst")))
                .andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/control/admins/" + target + "/role").with(as(actor)).contentType(MediaType.APPLICATION_JSON).content("{\"role\":\"analyst\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/admins/" + target + "/deactivate").with(as(actor))).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/admins/" + target + "/activate").with(as(actor))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/audit-log").with(as(actor))).andExpect(status().isForbidden());
    }

    @Test void validationAndSafeguards() throws Exception {
        String s = "ok-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/admins").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON).content(invite(s, "root")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("unknown_role"));
        mvc.perform(post("/api/v1/control/admins").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"subject\":\"\",\"displayName\":\"\",\"role\":\"support\"}")).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/control/admins").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON).content(invite(BOOT, "support")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("bootstrap_subject"));
        mvc.perform(post("/api/v1/control/admins/" + BOOT + "/deactivate").with(as(BOOT))).andExpect(status().isConflict());
        mvc.perform(put("/api/v1/control/admins/nobody-" + BookingApiTest.uid() + "/role").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"role\":\"support\"}")).andExpect(status().isNotFound());
        String other = "sa-" + BookingApiTest.uid();
        seed(other, "super_admin");
        mvc.perform(put("/api/v1/control/admins/" + other + "/role").with(as(other)).contentType(MediaType.APPLICATION_JSON).content("{\"role\":\"support\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("self_change_forbidden"));
        mvc.perform(post("/api/v1/control/admins/" + other + "/deactivate").with(as(other))).andExpect(status().isConflict());
    }

    @Test void listFiltersPagesAndReportsBootstrapSubjects() throws Exception {
        String a = "lf-" + BookingApiTest.uid(), b = "lf-" + BookingApiTest.uid();
        seed(a, "analyst");
        seed(b, "analyst");
        jdbc.sql("UPDATE control_operator SET active = false, deactivated_at = clock_timestamp() WHERE subject = :s").param("s", b).update();
        mvc.perform(get("/api/v1/control/admins").param("role", "analyst").param("active", "true").param("q", a).with(as(BOOT)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].subject").value(a))
                .andExpect(jsonPath("$.bootstrapSubjects[0]").value(BOOT));
        mvc.perform(get("/api/v1/control/admins").param("role", "analyst").param("active", "false").param("q", b).with(as(BOOT)))
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].active").value(false));
        mvc.perform(get("/api/v1/control/admins").param("limit", "0").with(as(BOOT))).andExpect(status().isUnprocessableEntity());
        mvc.perform(get("/api/v1/control/admins").param("role", "root").with(as(BOOT))).andExpect(status().isUnprocessableEntity());
    }

    @Test void exportIsSuperAdminOnlyFormulaSafeAndAudited() throws Exception {
        String subject = "op-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, '=HYPERLINK(1)', 'support', 'seed')")
                .param("s", subject).update();
        mvc.perform(get("/api/v1/control/admins/export").with(as(subject))).andExpect(status().isForbidden());
        String csv = mvc.perform(get("/api/v1/control/admins/export").with(as(BOOT)).param("q", subject)).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        assertThat(csv).contains("subject,display_name,role,active,invited_by,created_at,deactivated_at", subject + ",'=HYPERLINK(1),support,true,seed,");
        mvc.perform(get("/api/v1/control/admins/export").with(as(BOOT)).param("role", "root")).andExpect(status().isUnprocessableEntity());
        mvc.perform(get("/api/v1/control/audit-log").param("action", "operator.exported").with(as(BOOT)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.items[0].after.rows").value(1));
    }

    @Test void auditLogFiltersAndRejectsBadQueries() throws Exception {
        String t = "al-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/admins").with(as(BOOT)).contentType(MediaType.APPLICATION_JSON).content(invite(t, "catalog"))).andExpect(status().isCreated());
        mvc.perform(get("/api/v1/control/audit-log").param("actor", BOOT).param("action", "operator.invited").param("targetId", t)
                        .param("from", "2020-01-01T00:00:00Z").param("limit", "1").with(as(BOOT)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].after.role").value("catalog")).andExpect(jsonPath("$.items[0].before").doesNotExist());
        mvc.perform(get("/api/v1/control/audit-log").param("targetId", t).param("to", "2020-01-01T00:00:00Z").with(as(BOOT)))
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/control/audit-log").param("limit", "101").with(as(BOOT))).andExpect(status().isUnprocessableEntity());
        mvc.perform(get("/api/v1/control/audit-log").param("from", "yesterday").with(as(BOOT))).andExpect(status().isUnprocessableEntity());
        mvc.perform(get("/api/v1/control/audit-log").param("targetType", "payment").with(as(BOOT))).andExpect(status().isUnprocessableEntity());
    }

    @Test
    void configurationChangesAreListedForAuditReadersOnly() throws Exception {
        jdbc.sql("INSERT INTO control_configuration_event (actor_subject, action, resource_id) VALUES ('cfg-actor', 'settings.test_change', 'cfg-1')").update();
        mvc.perform(get("/api/v1/control/configuration-log").param("actor", "cfg-actor").param("action", "settings.test_change").with(as(BOOT)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].resourceId").value("cfg-1"));
        mvc.perform(get("/api/v1/control/configuration-log").param("limit", "101").with(as(BOOT))).andExpect(status().isUnprocessableEntity());
        mvc.perform(get("/api/v1/control/configuration-log").with(as("nobody-operator"))).andExpect(status().isForbidden());
    }
}
