package com.zangar.homeservices;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Versioned security policies: a second operator approves, history is never rewritten. Own database. */
@SpringBootTest
@AutoConfigureMockMvc
class SecurityPolicyApiTest extends IntegrationBase {
    private static final String BASE = "/api/v1/control/security/policies";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("security_policy");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode call(MockHttpServletRequestBuilder request, RequestPostProcessor who, String body, int expected)
            throws Exception {
        request.with(who);
        if (body != null) request.contentType("application/json").content(body);
        String response = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
        return response.isEmpty() ? null : BookingApiTest.JSON.readTree(response);
    }

    private RequestPostProcessor operator(String role) {
        String subject = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')")
                .param("s", subject).param("r", role).update();
        return OperatorRbacTest.operator(subject);
    }

    private static String draft(int basedOn, String title, String text) {
        return "{\"basedOn\":" + basedOn + ",\"title\":\"" + title + "\",\"body\":\"" + text + "\",\"reason\":\"r\"}";
    }

    private static String decision(String decision) {
        return "{\"decision\":\"" + decision + "\",\"reason\":\"reviewed\"}";
    }

    @Test void aVersionTakesEffectOnlyWhenAnotherOperatorApprovesIt() throws Exception {
        RequestPostProcessor author = operator("super_admin"), approver = operator("super_admin");
        assertThat(call(get(BASE), author, null, 200).size()).isEqualTo(9);

        call(post(BASE + "/backup/versions"), author, draft(0, "Backups", "daily"), 200);
        assertThat(call(post(BASE + "/backup/versions/1/decision"), author, decision("APPROVED"), 403).get("code").asString())
                .isEqualTo("second_operator_required");
        assertThat(call(post(BASE + "/backup/versions"), approver, draft(1, "Other", "x"), 409).get("code").asString())
                .isEqualTo("draft_pending");
        JsonNode first = call(post(BASE + "/backup/versions/1/decision"), approver, decision("APPROVED"), 200)
                .get("versions").get(0);
        assertThat(first.get("status").asString()).isEqualTo("APPROVED");
        assertThat(first.get("inForce").asBoolean()).isTrue();
        assertThat(call(post(BASE + "/backup/versions/1/decision"), approver, decision("REJECTED"), 409).get("code").asString())
                .isEqualTo("version_decided");

        call(post(BASE + "/backup/versions"), author, draft(1, "Backups", "weekly"), 200);
        JsonNode pending = call(get(BASE + "/backup"), author, null, 200).get("versions");
        assertThat(pending.get(1).get("inForce").asBoolean()).isTrue();
        call(post(BASE + "/backup/versions/2/decision"), approver, decision("APPROVED"), 200);

        // going back copies the old text into a new version, approved like any other
        assertThat(call(post(BASE + "/backup/versions"), author, draft(1, "t", "b"), 409).get("code").asString())
                .isEqualTo("version_conflict");
        JsonNode restored = call(post(BASE + "/backup/versions"), author,
                "{\"basedOn\":2,\"restoredFrom\":1,\"reason\":\"roll back\"}", 200).get("versions").get(0);
        assertThat(restored.get("body").asString()).isEqualTo("daily");
        assertThat(restored.get("restoredFrom").asInt()).isEqualTo(1);
        call(post(BASE + "/backup/versions/3/decision"), author, decision("REJECTED"), 200);
        JsonNode summary = call(get(BASE), author, null, 200).valueStream()
                .filter(p -> "backup".equals(p.get("key").asString())).findFirst().orElseThrow();
        assertThat(summary.get("inForceVersion").asInt()).isEqualTo(2);
        assertThat(summary.get("latestVersion").asInt()).isEqualTo(3);
        assertThat(summary.get("pendingVersion").isNull()).isTrue();
        call(post(BASE + "/backup/versions"), author, "{\"basedOn\":3,\"restoredFrom\":3,\"reason\":\"r\"}", 400);
        assertThat(jdbc.sql("SELECT count(*) FROM control_audit_log WHERE target_type = 'security_policy'")
                .query(Long.class).single()).isEqualTo(6);
    }

    @Test void readingNeedsTheSecurityPermissionAndInputIsChecked() throws Exception {
        RequestPostProcessor admin = operator("super_admin"), support = operator("support");
        call(get(BASE), support, null, 403);
        call(post(BASE + "/access/versions"), support, draft(0, "t", "b"), 403);
        call(get(BASE + "/unknown"), admin, null, 404);
        call(post(BASE + "/access/versions/1/decision"), admin, decision("APPROVED"), 404);
        call(post(BASE + "/access/versions"), admin, "{\"basedOn\":0,\"reason\":\"r\"}", 400);
        call(post(BASE + "/access/versions"), admin, "{\"basedOn\":0,\"title\":\"t\",\"body\":\"b\",\"reason\":\" \"}", 400);
    }

    @Test void theDatabaseKeepsHistoryAndRefusesSelfApproval() throws Exception {
        call(post(BASE + "/vendor_review/versions"), operator("super_admin"), draft(0, "Vendors", "review"), 200);
        assertThatThrownBy(() -> jdbc.sql("INSERT INTO security_policy_decision (policy_key, version, decision, reason, decided_by) "
                + "SELECT policy_key, version, 'APPROVED', 'r', authored_by FROM security_policy_version "
                + "WHERE policy_key = 'vendor_review'").update()).hasMessageContaining("another operator");
        assertThatThrownBy(() -> jdbc.sql("UPDATE security_policy_version SET body = 'x'").update())
                .hasMessageContaining("append-only");
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM security_policy_version").update()).hasMessageContaining("append-only");
    }
}
