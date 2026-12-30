package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class PrivacyApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static String person() {
        return "privacy-" + BookingApiTest.uid();
    }

    private void support(String owner, String text) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO support_request(id, owner_subject, category, message) VALUES (:id, :s, 'app', :m)")
                .param("id", id).param("s", owner).param("m", text).update();
        jdbc.sql("INSERT INTO support_message(id, support_id, author_role, author_subject, body) VALUES (:id, :r, 'control', 'operator-x', 'operator words')")
                .param("id", UUID.randomUUID()).param("r", id).update();
    }

    @Test
    void exportHoldsOnlyTheCallersOwnData() throws Exception {
        String me = person(), other = person();
        for (String[] p : new String[][] {{me, "Mine"}, {other, "Theirs"}}) {
            mvc.perform(put("/api/v1/me/profile").with(BookingApiTest.as(p[0], "consumer")).contentType("application/json")
                    .content("{\"displayName\":\"" + p[1] + "\"}")).andExpect(status().isOk());
            support(p[0], p[1] + " question");
        }
        String body = mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.profile[0].display_name").value("Mine"))
                .andExpect(jsonPath("$.data.supportRequests.length()").value(1))
                .andExpect(jsonPath("$.data.orders").isArray())
                .andReturn().getResponse().getContentAsString();
        assertThat(body).contains("Mine question").doesNotContain("Theirs", "operator words", "operator-x", other);
        assertThat(jdbc.sql("SELECT count(*) FROM security_event WHERE action = 'account.data_export' AND actor_subject = :s")
                .param("s", me).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void exportIsLimitedPerPersonAndNeedsASignIn() throws Exception {
        String me = person();
        for (int i = 0; i < 3; i++) {
            mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk());
        }
        mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer")))
                .andExpect(status().isTooManyRequests()).andExpect(jsonPath("$.code").value("export_rate_limited"));
        mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(person(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/me/data-export")).andExpect(status().isUnauthorized());
    }

    @Test
    void acceptanceRecordsTheCurrentVersionOnceAndCannotBeChanged() throws Exception {
        String me = person();
        mvc.perform(get("/api/v1/me/legal").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.documents[0].accepted").value(false))
                .andExpect(jsonPath("$.documents[0].draft").value(true));
        for (int i = 0; i < 2; i++) {
            accept(me, "terms", "draft-2026-12-23").andExpect(status().isOk())
                    .andExpect(jsonPath("$.documents[0].accepted").value(true))
                    .andExpect(jsonPath("$.documents[1].accepted").value(false));
        }
        accept(me, "privacy", "1.0").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("legal_version_outdated"));
        accept(me, "cookies", "draft-2026-12-23").andExpect(status().isBadRequest());
        assertThat(jdbc.sql("SELECT count(*) FROM legal_acceptance WHERE subject = :s").param("s", me).query(Integer.class).single())
                .isEqualTo(1);
        for (String change : new String[] {"UPDATE legal_acceptance SET version = 'x'", "DELETE FROM legal_acceptance"}) {
            assertThatThrownBy(() -> jdbc.sql(change + " WHERE subject = :s").param("s", me).update())
                    .hasMessageContaining("append-only");
        }
    }

    private org.springframework.test.web.servlet.ResultActions accept(String sub, String document, String version) throws Exception {
        return mvc.perform(post("/api/v1/me/legal/acceptances").with(BookingApiTest.as(sub, "consumer"))
                .contentType("application/json")
                .content("{\"document\":\"" + document + "\",\"version\":\"" + version + "\"}"));
    }
}
