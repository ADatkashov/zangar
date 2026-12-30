package com.zangar.homeservices;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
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
import static org.assertj.core.api.Assertions.assertThatThrownBy;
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
        jdbc.sql("INSERT INTO legal_acceptance(subject, document, version) VALUES (:s, 'terms', 'draft-1')").param("s", sub).update();
        jdbc.sql("INSERT INTO account_data_export(subject, exported_at) VALUES (:s, current_timestamp)").param("s", sub).update();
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

    @Test void erasesRestrictionTextsAndKeepsTheHistory() throws Exception {
        String sub = client("appealed");
        UUID restriction = UUID.randomUUID();
        jdbc.sql("INSERT INTO control_client_block (subject, reason, blocked_by) VALUES (:s, 'about them', 'op')").param("s", sub).update();
        jdbc.sql("INSERT INTO account_restriction (id, subject_type, subject_id, reason, party_note, source, created_by) "
                + "VALUES (:id, 'client', :s, 'about them', 'note', 'operator', 'op')").param("id", restriction).param("s", sub).update();
        jdbc.sql("INSERT INTO restriction_appeal (id, restriction_id, message, created_by) VALUES (:id, :r, 'my words', :s)")
                .param("id", UUID.randomUUID()).param("r", restriction).param("s", sub).update();

        ReflectionTestUtils.invokeMethod(context.getBean("accountDeletionSweeper"), "sweep");

        assertThat(state(sub)).isEqualTo("completed");
        assertThat(jdbc.sql("SELECT count(*) FROM account_restriction r JOIN restriction_appeal a ON a.restriction_id = r.id "
                + "WHERE r.id = :id AND r.erased_at IS NOT NULL AND a.erased_at IS NOT NULL AND a.status = 'pending' "
                + "AND num_nonnulls(r.reason, r.party_note, r.lift_reason, a.message, a.decision_reason) = 0")
                .param("id", restriction).query(Integer.class).single()).isEqualTo(1);
        assertThat(jdbc.sql("SELECT reason FROM control_client_block WHERE subject = :s").param("s", sub).query(String.class).single())
                .isEqualTo("erased");
        // Ending it later keeps nothing written about the person; erased text cannot be put back.
        jdbc.sql("UPDATE account_restriction SET lifted_at = clock_timestamp(), lifted_by = 'op', lift_kind = 'operator', "
                + "lift_reason = 'late note' WHERE id = :id").param("id", restriction).update();
        jdbc.sql("UPDATE restriction_appeal SET status = 'rejected', decided_by = 'op', decided_at = clock_timestamp(), "
                + "decision_reason = 'late note' WHERE restriction_id = :id").param("id", restriction).update();
        assertThat(jdbc.sql("SELECT count(*) FROM account_restriction r JOIN restriction_appeal a ON a.restriction_id = r.id "
                + "WHERE r.id = :id AND num_nonnulls(r.lift_reason, a.decision_reason) = 0").param("id", restriction)
                .query(Integer.class).single()).isEqualTo(1);
        assertThatThrownBy(() -> jdbc.sql("UPDATE restriction_appeal SET message = 'back' WHERE restriction_id = :id")
                .param("id", restriction).update()).hasMessageContaining("decided once");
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
        assertThat(rows("user_profile", "subject", ok) + rows("user_address", "owner_subject", ok) + rows("mkt_consent", "subject", ok)
                + rows("legal_acceptance", "subject", ok) + rows("account_data_export", "subject", ok)).isZero();
        assertThat(state(failing)).isEqualTo("pending");
        assertThat(rows("user_profile", "subject", failing)).isEqualTo(1);
        assertThat(state(staff)).isEqualTo("pending");
        assertThat(rows("user_profile", "subject", staff)).isEqualTo(1);
    }
}
