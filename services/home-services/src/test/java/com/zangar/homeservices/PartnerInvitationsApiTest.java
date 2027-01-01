package com.zangar.homeservices;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.onboarding.application.BusinessEntitlements;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.MediaType;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** ADR 015 step 4: invitations are phone-bound, single-use, time-limited and tenant-scoped; OWNER is never invitable. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class PartnerInvitationsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    static final Map<String, String> VERIFIED = new ConcurrentHashMap<>();

    static final Map<String, Boolean> ASKED_IN_TRANSACTION = new ConcurrentHashMap<>();

    @TestConfiguration
    static class Fake {
        @Bean @Primary
        IdentityAdminClient fakeIdentities() {
            return new IdentityAdminClient() {
                @Override public java.util.List<Session> sessions(String userId) { return java.util.List.of(); }
                @Override public void deleteSession(String userId, String sessionId) {}
                @Override public java.util.List<Credential> credentials(String userId) { return java.util.List.of(); }
                @Override public void deleteCredential(String userId, String credentialId) {}
                @Override public Optional<String> verifiedPhone(String userId) {
                    ASKED_IN_TRANSACTION.put(userId, org.springframework.transaction.support.TransactionSynchronizationManager.isActualTransactionActive());
                    return Optional.ofNullable(VERIFIED.get(userId));
                }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;
    @Autowired BusinessEntitlements entitlements;
    private static final ObjectMapper JSON = new ObjectMapper();

    private void member(String subject, UUID partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                .param("s", subject).param("p", partner).param("r", role).update();
    }

    private ResultActions invite(String caller, String phone, String role) throws Exception {
        return mvc.perform(post("/api/v1/partner/invitations").with(BookingApiTest.as(caller, "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"phone\":\"" + phone + "\",\"role\":\"" + role + "\"}"));
    }

    private static RequestPostProcessor applicant(String subject) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_business_applicant"));
    }

    private ResultActions accept(String subject) throws Exception {
        return mvc.perform(post("/api/v1/business-onboarding/invitation/accept").with(applicant(subject)));
    }

    @Test void identityIsAskedWithoutHoldingADatabaseConnection() throws Exception {
        String guest = "guest-tx-" + BookingApiTest.uid();
        VERIFIED.put(guest, "+77000000001"); // nobody invited this number
        accept(guest).andExpect(status().isNotFound());
        org.assertj.core.api.Assertions.assertThat(ASKED_IN_TRANSACTION.get(guest)).isFalse();
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void invitationRulesAndAcceptance() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(38);
        String owner = job.business();
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", owner).query(UUID.class).single();
        member("i-manager", partner, "MANAGER");
        member("i-staff", partner, "STAFF");

        // who may invite whom
        invite(owner, "+77010000001", "OWNER").andExpect(status().isBadRequest());
        invite(owner, "not-a-phone", "STAFF").andExpect(status().isBadRequest());
        invite("i-staff", "+77010000001", "VIEWER").andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("insufficient_role"));
        invite("i-manager", "+77010000002", "MANAGER").andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("insufficient_role"));
        invite("i-manager", "+77010000002", "STAFF").andExpect(status().isCreated())
                .andExpect(jsonPath("$.delivery").value("not_sent")).andExpect(jsonPath("$.role").value("STAFF"));
        invite(owner, "+77010000002", "VIEWER").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invite_exists"));
        String body = invite(owner, "+77010000003", "MANAGER").andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        JsonNode created = JSON.readTree(body);

        mvc.perform(get("/api/v1/partner/invitations").with(BookingApiTest.as(owner, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(2));
        mvc.perform(get("/api/v1/partner/invitations").with(BookingApiTest.as("i-staff", "business")))
                .andExpect(status().isForbidden());

        // another business can neither see nor revoke it
        JobFlow.Job other = new JobFlow(mvc).jobAtArrived(39);
        mvc.perform(delete("/api/v1/partner/invitations/" + created.get("id").asText()).with(BookingApiTest.as(other.business(), "business")))
                .andExpect(status().isNotFound());

        // acceptance: needs a verified phone and a matching pending invitation
        accept("guest-unverified").andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("invite_phone_not_verified"));
        VERIFIED.put("guest-nobody", "+77019999999");
        accept("guest-nobody").andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("invite_not_found"));
        VERIFIED.put("guest-1", "+77010000002");
        org.assertj.core.api.Assertions.assertThat(entitlements.active("guest-1")).isFalse();
        accept("guest-1").andExpect(status().isOk()).andExpect(jsonPath("$.role").value("STAFF"));
        org.assertj.core.api.Assertions.assertThat(entitlements.active("guest-1")).isTrue();
        mvc.perform(get("/api/v1/partner/access").with(BookingApiTest.as("guest-1", "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("STAFF"));
        accept("guest-1").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_member"));
        // single use: the same number cannot claim it again with another account
        VERIFIED.put("guest-2", "+77010000002");
        accept("guest-2").andExpect(status().isNotFound());

        // revoked and expired invitations cannot be claimed
        mvc.perform(delete("/api/v1/partner/invitations/" + created.get("id").asText()).with(BookingApiTest.as(owner, "business")))
                .andExpect(status().isNoContent());
        VERIFIED.put("guest-3", "+77010000003");
        accept("guest-3").andExpect(status().isNotFound());
        invite(owner, "+77010000004", "VIEWER").andExpect(status().isCreated());
        jdbc.sql("UPDATE partner_member_invite SET expires_at = now() - interval '1 minute' WHERE phone = '+77010000004'").update();
        VERIFIED.put("guest-4", "+77010000004");
        accept("guest-4").andExpect(status().isNotFound());
        invite(owner, "+77010000004", "VIEWER").andExpect(status().isCreated()); // an expired one no longer blocks

        // Control sees the whole story, newest first, without phone numbers
        mvc.perform(put("/api/v1/partner/members/guest-1/role").with(BookingApiTest.as(owner, "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"role\":\"VIEWER\"}")).andExpect(status().isOk());
        String audit = mvc.perform(get("/api/v1/control/partners/" + partner + "/member-audit").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        org.assertj.core.api.Assertions.assertThat(audit).contains("ROLE_CHANGED", "INVITE_CREATED", "INVITE_REVOKED", "INVITE_ACCEPTED")
                .doesNotContain("+7701");
        org.assertj.core.api.Assertions.assertThat(JSON.readTree(audit).get(0).get("action").asString()).isEqualTo("ROLE_CHANGED");
        mvc.perform(get("/api/v1/control/partners/" + partner + "/member-audit").with(BookingApiTest.as(owner, "business")))
                .andExpect(status().isForbidden());
    }

    @Test void changingTheProfileAsksIdentityOutsideTheTransaction() throws Exception {
        String me = "profile-" + UUID.randomUUID();
        for (String[] change : new String[][]{{"/api/v1/me/profile", "{\"displayName\":\"A\"}"}, {"/api/v1/me/profile/city", "{\"city\":\"astana\"}"}}) {
            ASKED_IN_TRANSACTION.remove(me);
            mvc.perform(org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put(change[0]).with(BookingApiTest.as(me, "consumer"))
                    .contentType(MediaType.APPLICATION_JSON).content(change[1])).andExpect(status().isOk());
            org.assertj.core.api.Assertions.assertThat(ASKED_IN_TRANSACTION.get(me)).isFalse();
        }
    }
}
