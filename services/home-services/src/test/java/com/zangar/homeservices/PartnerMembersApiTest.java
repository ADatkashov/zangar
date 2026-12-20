package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** ADR 015 step 3: own access, member list, role changes and the last-owner guard. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class PartnerMembersApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    private void member(String subject, UUID partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                .param("s", subject).param("p", partner).param("r", role).update();
    }

    private org.springframework.test.web.servlet.ResultActions setRole(String caller, String target, String role) throws Exception {
        return mvc.perform(put("/api/v1/partner/members/" + target + "/role").with(BookingApiTest.as(caller, "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"role\":\"" + role + "\"}"));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void accessListAndRoleChanges() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(37);
        String owner = job.business();
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", owner)
                .query(UUID.class).single();
        member("m-manager", partner, "MANAGER");
        member("m-viewer", partner, "VIEWER");

        mvc.perform(get("/api/v1/partner/access").with(BookingApiTest.as(owner, "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("OWNER"))
                .andExpect(jsonPath("$.permissions", org.hamcrest.Matchers.hasItem("MEMBERS_MANAGE")));
        mvc.perform(get("/api/v1/partner/access").with(BookingApiTest.as("m-viewer", "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.role").value("VIEWER"))
                .andExpect(jsonPath("$.permissions", org.hamcrest.Matchers.not(org.hamcrest.Matchers.hasItem("FINANCE_READ"))));
        mvc.perform(get("/api/v1/partner/access").with(BookingApiTest.as("nobody", "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));

        for (String ok : new String[] {owner, "m-manager"}) {
            mvc.perform(get("/api/v1/partner/members").with(BookingApiTest.as(ok, "business")))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(3));
        }
        mvc.perform(get("/api/v1/partner/members").with(BookingApiTest.as("m-viewer", "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));

        setRole("m-manager", "m-viewer", "STAFF").andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("insufficient_role"));
        setRole(owner, "m-viewer", "STAFF").andExpect(status().isOk()).andExpect(jsonPath("$.role").value("STAFF"));
        setRole(owner, "m-viewer", "GOD").andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("validation_failed"));
        setRole(owner, "ghost", "STAFF").andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("member_not_found"));

        // the only owner cannot be demoted, not even by themselves
        setRole(owner, owner, "MANAGER").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("last_owner"));
        // with a second owner the first may step down
        setRole(owner, "m-manager", "OWNER").andExpect(status().isOk());
        setRole(owner, owner, "MANAGER").andExpect(status().isOk());
    }
}
