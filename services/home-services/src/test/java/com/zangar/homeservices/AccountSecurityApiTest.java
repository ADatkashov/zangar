package com.zangar.homeservices;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Account security (refs 38-40): own sessions/credentials only, password credential protected, role gates. */
@SpringBootTest
@AutoConfigureMockMvc
class AccountSecurityApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    static final Map<String, List<IdentityAdminClient.Session>> SESSIONS = new ConcurrentHashMap<>();
    static final Map<String, List<IdentityAdminClient.Credential>> CREDENTIALS = new ConcurrentHashMap<>();
    static final List<String> DELETED_SESSIONS = new ArrayList<>();
    static final List<String> DELETED_CREDENTIALS = new ArrayList<>();

    static final String SID = "11111111-1111-4111-8111-111111111111";
    static final String OTHER_SID = "22222222-2222-4222-8222-222222222222";
    static final String PASSWORD_CRED = "33333333-3333-4333-8333-333333333333";
    static final String PASSKEY_CRED = "44444444-4444-4444-8444-444444444444";
    static final String OTP_CRED = "55555555-5555-4555-8555-555555555555";

    @TestConfiguration
    static class Fake {
        @Bean @Primary
        IdentityAdminClient fakeIdentities() {
            return new IdentityAdminClient() {
                @Override public List<Session> sessions(String userId) {
                    return SESSIONS.getOrDefault(userId, List.of());
                }
                @Override public void deleteSession(String userId, String sessionId) {
                    DELETED_SESSIONS.add(userId + ":" + sessionId);
                }
                @Override public List<Credential> credentials(String userId) {
                    return CREDENTIALS.getOrDefault(userId, List.of());
                }
                @Override public void deleteCredential(String userId, String credentialId) {
                    DELETED_CREDENTIALS.add(userId + ":" + credentialId);
                }
            };
        }
    }

    @Autowired MockMvc mvc;

    private static RequestPostProcessor consumer(String subject) {
        return signedIn(subject, Instant.now());
    }

    private static RequestPostProcessor signedIn(String subject, Instant at) {
        return jwt().jwt(j -> j.subject(subject).claim("sid", SID).claim("auth_time", at.getEpochSecond()))
                .authorities(new SimpleGrantedAuthority("ROLE_consumer"));
    }

    @Test void ownSessionsAndCredentialsOnly() throws Exception {
        String me = "sec-" + BookingApiTest.uid();
        String other = "sec-" + BookingApiTest.uid();
        SESSIONS.put(me, List.of(
                new IdentityAdminClient.Session(SID, "1.2.3.4", Instant.parse("2026-12-12T10:00:00Z"), Instant.parse("2026-12-12T11:00:00Z"), List.of("zangar-client")),
                new IdentityAdminClient.Session(OTHER_SID, "5.6.7.8", Instant.parse("2026-12-11T10:00:00Z"), Instant.parse("2026-12-11T11:00:00Z"), List.of("zangar-client"))));
        CREDENTIALS.put(me, List.of(
                new IdentityAdminClient.Credential(PASSWORD_CRED, "password", null, Instant.parse("2026-12-01T10:00:00Z")),
                new IdentityAdminClient.Credential(PASSKEY_CRED, "webauthn-passwordless", "Pixel", Instant.parse("2026-12-02T10:00:00Z")),
                new IdentityAdminClient.Credential(OTP_CRED, "otp", "Authenticator", Instant.parse("2026-12-02T10:00:00Z"))));

        mvc.perform(get("/api/v1/me/security/sessions").with(consumer(me))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(2))
                .andExpect(jsonPath("$[0].id").value(SID))
                .andExpect(jsonPath("$[0].current").value(true))
                .andExpect(jsonPath("$[0].ipAddress").value("1.2.3.4"))
                .andExpect(jsonPath("$[1].current").value(false));
        // another subject sees only their own (empty) list: the fake is keyed by subject, the controller never takes one from input
        mvc.perform(get("/api/v1/me/security/sessions").with(consumer(other))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(0));

        // terminate all others keeps the current sid
        mvc.perform(delete("/api/v1/me/security/sessions").with(consumer(me))).andExpect(status().isNoContent());
        assertThat(DELETED_SESSIONS).containsExactly(me + ":" + OTHER_SID);

        mvc.perform(get("/api/v1/me/security/credentials").with(consumer(me))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(3))
                .andExpect(jsonPath("$[1].type").value("webauthn-passwordless"))
                .andExpect(jsonPath("$[1].label").value("Pixel"));

        // the password-type credential backs phone sign-in and is refused
        mvc.perform(delete("/api/v1/me/security/credentials/" + PASSWORD_CRED).with(consumer(me))).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("credential_protected"));
        mvc.perform(delete("/api/v1/me/security/credentials/" + UUID.randomUUID()).with(consumer(me))).andExpect(status().isNotFound());
        // a passkey cannot be removed around Identity's re-authentication, however fresh the token
        mvc.perform(delete("/api/v1/me/security/credentials/" + PASSKEY_CRED).with(consumer(me))).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("passkey_managed_by_identity"));
        // an operator's authenticator needs a recent sign-in
        mvc.perform(delete("/api/v1/me/security/credentials/" + OTP_CRED).with(signedIn(me, Instant.now().minusSeconds(400))))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("reauth_required"));
        assertThat(DELETED_CREDENTIALS).isEmpty();
        mvc.perform(delete("/api/v1/me/security/credentials/" + OTP_CRED).with(consumer(me))).andExpect(status().isNoContent());
        assertThat(DELETED_CREDENTIALS).containsExactly(me + ":" + OTP_CRED);

        mvc.perform(get("/api/v1/me/security/sessions").with(BookingApiTest.as("biz-" + BookingApiTest.uid(), "business"))).andExpect(status().isForbidden());
        MockHttpServletRequestBuilder anon = get("/api/v1/me/security/sessions");
        mvc.perform(anon).andExpect(status().isUnauthorized());
    }
}
