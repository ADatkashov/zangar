package com.zangar.homeservices;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicBoolean;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.test.web.servlet.MockMvc;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** B13 invite lifecycle: partner invite -> verified-phone acceptance -> auto-link (idempotent, scoped). */
@SpringBootTest
@AutoConfigureMockMvc
class SpecialistInviteApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    static final Map<String, String> PHONES = new ConcurrentHashMap<>();

    static final AtomicBoolean IN_TRANSACTION = new AtomicBoolean();

    @TestConfiguration
    static class FakeIdentities {
        @Bean @Primary
        IdentityAdminClient fake() {
            return new IdentityAdminClient() {
                @Override public List<Session> sessions(String userId) { return List.of(); }
                @Override public void deleteSession(String userId, String sessionId) {}
                @Override public List<Credential> credentials(String userId) { return List.of(); }
                @Override public void deleteCredential(String userId, String credentialId) {}
                @Override public Optional<String> verifiedPhone(String userId) {
                    IN_TRANSACTION.set(TransactionSynchronizationManager.isActualTransactionActive());
                    return Optional.ofNullable(PHONES.get(userId));
                }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private String biz;
    private String partnerIdText;

    private void newPartner() throws Exception {
        biz = "biz-" + BookingApiTest.uid();
        partnerIdText = BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/control/partners")
                        .with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"F " + biz + "\",\"memberSubject\":\"" + biz + "\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
    }

    private UUID invite(String phone) throws Exception {
        String body = mvc.perform(post("/api/v1/partner/specialists/invite")
                        .with(BookingApiTest.as(biz, "business")).contentType("application/json")
                        .content("{\"name\":\"Мастер " + phone + "\",\"phone\":\"" + phone + "\"}"))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.linked").value(false))
                .andExpect(jsonPath("$.available").value(false))
                .andExpect(jsonPath("$.inviteStatus").value("pending"))
                .andReturn().getResponse().getContentAsString();
        return UUID.fromString(BookingApiTest.JSON.readTree(body).get("id").asString());
    }

    @Test void inviteAcceptAutoLinksByVerifiedPhoneAndIsIdempotent() throws Exception {
        newPartner();
        String phone = "+7701" + java.util.concurrent.ThreadLocalRandom.current().nextInt(1000000, 7000000);
        UUID specialist = invite(phone);
        // duplicate phone at the same partner is a conflict
        mvc.perform(post("/api/v1/partner/specialists/invite").with(BookingApiTest.as(biz, "business"))
                        .contentType("application/json").content("{\"name\":\"Второй\",\"phone\":\"" + phone + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_already_exists"));
        String pro = "pro-invite-" + BookingApiTest.uid();
        // not linked yet: the profile refuses…
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(pro, "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_specialist"));
        // …and acceptance without a verified phone is refused
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(pro, "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("invite_phone_not_verified"));
        // the master confirmed the number in Identity (the fake stands in for the admin seam)
        PHONES.put(pro, phone);
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(pro, "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(specialist.toString()))
                .andExpect(jsonPath("$.available").value(true));
        assertFalse(IN_TRANSACTION.get(), "Identity must be asked without holding a database connection");
        mvc.perform(get("/api/v1/pro/me").with(BookingApiTest.as(pro, "pro"))).andExpect(status().isOk());
        // idempotent: accepting again returns the same profile
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(pro, "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(specialist.toString()));
        // the partner now sees the linked specialist without an invite state
        mvc.perform(get("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + specialist + "')].linked").value(org.hamcrest.Matchers.hasItem(true)))
                .andExpect(jsonPath("$[?(@.id=='" + specialist + "')].inviteStatus").value(org.hamcrest.Matchers.hasItem(org.hamcrest.Matchers.nullValue())));
        // resend on a linked specialist is refused
        mvc.perform(post("/api/v1/partner/specialists/" + specialist + "/invite/resend").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_linked"));
    }

    @Test void inviteNotFoundForUnknownPhoneExpiredInviteAndDeactivatedSpecialist() throws Exception {
        newPartner();
        String stranger = "pro-stranger-" + BookingApiTest.uid();
        PHONES.put(stranger, "+77019999999");
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(stranger, "pro")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("invite_not_found"));

        String expiredPhone = "+77018888888";
        UUID expired = invite(expiredPhone);
        jdbc.sql("UPDATE specialist SET invite_expires_at = now() - interval '1 day' WHERE id = :id")
                .param("id", expired).update();
        String proExpired = "pro-expired-" + BookingApiTest.uid();
        PHONES.put(proExpired, expiredPhone);
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(proExpired, "pro")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("invite_not_found"));

        String offPhone = "+77017777777";
        UUID off = invite(offPhone);
        mvc.perform(put("/api/v1/partner/specialists/" + off).with(BookingApiTest.as(biz, "business"))
                        .contentType("application/json")
                        .content("{\"name\":\"Мастер\",\"active\":false,\"available\":false}"))
                .andExpect(status().isOk());
        String proOff = "pro-off-" + BookingApiTest.uid();
        PHONES.put(proOff, offPhone);
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(proOff, "pro")))
                .andExpect(status().isNotFound());
        // the business role cannot accept invites, and another tenant cannot resend ours
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isForbidden());
        String otherBiz = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"name\":\"Other " + otherBiz + "\",\"memberSubject\":\"" + otherBiz + "\"}"))
                .andExpect(status().isCreated());
        mvc.perform(post("/api/v1/partner/specialists/" + expired + "/invite/resend").with(BookingApiTest.as(otherBiz, "business")))
                .andExpect(status().isNotFound());
    }

    @Test void resendRefreshesPendingInvite() throws Exception {
        newPartner();
        UUID specialist = invite("+77016666666");
        jdbc.sql("UPDATE specialist SET invite_expires_at = now() - interval '1 hour' WHERE id = :id")
                .param("id", specialist).update();
        mvc.perform(post("/api/v1/partner/specialists/" + specialist + "/invite/resend").with(BookingApiTest.as(biz, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.inviteStatus").value("pending"));
        String pro = "pro-resend-" + BookingApiTest.uid();
        PHONES.put(pro, "+77016666666");
        mvc.perform(post("/api/v1/pro/invite/accept").with(BookingApiTest.as(pro, "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.id").value(specialist.toString()));
    }
}
