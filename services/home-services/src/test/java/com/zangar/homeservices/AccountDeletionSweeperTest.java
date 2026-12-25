package com.zangar.homeservices;

import com.zangar.homeservices.account.infrastructure.IdentityAdminClient;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Execution of due deletion requests with the sweeper switched on. */
@SpringBootTest
@AutoConfigureMockMvc
class AccountDeletionSweeperTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.account-deletion.execute", () -> "true");
        r.add("zangar.account-deletion.sweep-initial-ms", () -> "3600000");
        r.add("zangar.account-deletion.grace-days", () -> "0");
    }

    static final Set<String> DISABLED = ConcurrentHashMap.newKeySet();

    @TestConfiguration
    static class Fakes {
        @Bean @Primary IdentityAdminClient fakeIdentities() {
            return new IdentityAdminClient() {
                @Override public List<Session> sessions(String userId) { return List.of(); }
                @Override public void deleteSession(String userId, String sessionId) {}
                @Override public List<Credential> credentials(String userId) { return List.of(); }
                @Override public void deleteCredential(String userId, String credentialId) {}
                @Override public void disableUser(String userId) {
                    if (userId.startsWith("fail")) throw new ApiException(HttpStatus.BAD_GATEWAY, "identity_admin_unavailable", "x");
                    DISABLED.add(userId);
                }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired ApplicationContext context;

    private String client(String prefix) throws Exception {
        String sub = prefix + "-" + BookingApiTest.uid();
        mvc.perform(put("/api/v1/me/profile").with(BookingApiTest.as(sub, "consumer")).contentType("application/json")
                .content("{\"displayName\":\"A\"}")).andExpect(status().isOk());
        jdbc.sql("INSERT INTO user_address(id, owner_subject, street) VALUES (:id, :s, 'x')").param("id", UUID.randomUUID()).param("s", sub).update();
        jdbc.sql("INSERT INTO mkt_consent(subject, channel, granted) VALUES (:s, 'push', true)").param("s", sub).update();
        mvc.perform(post("/api/v1/me/account-deletion").with(BookingApiTest.as(sub, "consumer")).contentType("application/json")
                .content("{\"confirm\":true}")).andExpect(status().isOk());
        return sub;
    }

    private int rows(String table, String column, String sub) {
        return jdbc.sql("SELECT count(*) FROM " + table + " WHERE " + column + " = :s").param("s", sub).query(Integer.class).single();
    }

    private String state(String sub) {
        return jdbc.sql("SELECT status FROM account_deletion_request WHERE subject = :s").param("s", sub).query(String.class).single();
    }

    @Test void executesDueRequestsOnceAndOneFailureDoesNotStopTheRest() throws Exception {
        String failing = client("fail");
        String ok = client("gone");
        String staff = client("staff");
        jdbc.sql("INSERT INTO control_operator(subject, display_name, role, invited_by) VALUES (:s, 'Op', 'support', 'test')").param("s", staff).update();

        Object sweeper = context.getBean("accountDeletionSweeper");
        ReflectionTestUtils.invokeMethod(sweeper, "sweep");
        ReflectionTestUtils.invokeMethod(sweeper, "sweep");

        assertThat(DISABLED).contains(ok).doesNotContain(failing, staff);
        assertThat(state(ok)).isEqualTo("completed");
        assertThat(rows("user_profile", "subject", ok) + rows("user_address", "owner_subject", ok) + rows("mkt_consent", "subject", ok)).isZero();
        assertThat(state(failing)).isEqualTo("pending");
        assertThat(rows("user_profile", "subject", failing)).isEqualTo(1);
        assertThat(state(staff)).isEqualTo("pending");
        assertThat(rows("user_profile", "subject", staff)).isEqualTo(1);
    }
}
