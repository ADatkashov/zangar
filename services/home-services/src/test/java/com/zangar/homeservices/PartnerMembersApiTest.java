package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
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
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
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
    void onlyOwnerMayEditTheCompanyProfile() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(37);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        String profile = """
                {"tradeName":"Fixture","description":"Service provider","city":"almaty",
                 "address":"Fixture 12","phone":"+77010000000"}""";
        for (String role : new String[] {"MANAGER", "STAFF", "VIEWER"}) {
            String subject = "profile-" + role;
            member(subject, partner, role);
            mvc.perform(put("/api/v1/partner/profile").with(BookingApiTest.as(subject, "business"))
                            .contentType(MediaType.APPLICATION_JSON).content(profile))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        }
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

    @Test
    @org.springframework.transaction.annotation.Transactional
    void staffSeesOnlyTheBookingsOfTheirLinkedSpecialist() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(55);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        UUID assigned = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :i").param("i", job.id()).query(UUID.class).single();
        UUID otherSpec = UUID.randomUUID();
        jdbc.sql("INSERT INTO specialist(id, partner_id, name, subject) VALUES (:i, :p, 'Other', 'other-pro')")
                .param("i", otherSpec).param("p", partner).update();
        member("st-assigned", partner, "STAFF");
        member("st-other", partner, "STAFF");
        member("st-unlinked", partner, "STAFF");
        member("v-all", partner, "VIEWER");
        member("mg", partner, "MANAGER");
        String list = "/api/v1/partner/booking-requests";
        String events = list + "/" + job.id() + "/events";

        // linking: OWNER only, same business, one member per specialist
        mvc.perform(put("/api/v1/partner/members/st-assigned/specialist").with(BookingApiTest.as("mg", "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"specialistId\":\"" + assigned + "\"}")).andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/partner/members/st-assigned/specialist").with(BookingApiTest.as(job.business(), "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"specialistId\":\"" + assigned + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.specialistId").value(assigned.toString()));
        mvc.perform(put("/api/v1/partner/members/st-other/specialist").with(BookingApiTest.as(job.business(), "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"specialistId\":\"" + assigned + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_taken"));
        mvc.perform(put("/api/v1/partner/members/st-other/specialist").with(BookingApiTest.as(job.business(), "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"specialistId\":\"" + UUID.randomUUID() + "\"}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("specialist_not_found"));
        mvc.perform(put("/api/v1/partner/members/st-other/specialist").with(BookingApiTest.as(job.business(), "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"specialistId\":\"" + otherSpec + "\"}")).andExpect(status().isOk());

        // reads: the linked specialist's booking only
        mvc.perform(get(list).with(BookingApiTest.as("st-assigned", "business"))).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get(events).with(BookingApiTest.as("st-assigned", "business"))).andExpect(status().isOk());
        for (String who : new String[] {"st-other", "st-unlinked"}) {
            mvc.perform(get(list).with(BookingApiTest.as(who, "business"))).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
            mvc.perform(get(events).with(BookingApiTest.as(who, "business"))).andExpect(status().isNotFound());
        }
        for (String who : new String[] {job.business(), "mg", "v-all"}) {
            mvc.perform(get(list).with(BookingApiTest.as(who, "business"))).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1));
            mvc.perform(get(events).with(BookingApiTest.as(who, "business"))).andExpect(status().isOk());
        }
        // company-wide statistics are not for STAFF
        mvc.perform(get("/api/v1/partner/team-stats").with(BookingApiTest.as("st-assigned", "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        mvc.perform(get("/api/v1/partner/team-stats?from=2026-12-01&to=2026-12-31").with(BookingApiTest.as("v-all", "business"))).andExpect(status().isOk());

        // unlink, and the audit records both steps
        mvc.perform(put("/api/v1/partner/members/st-assigned/specialist").with(BookingApiTest.as(job.business(), "business"))
                .contentType(MediaType.APPLICATION_JSON).content("{\"specialistId\":null}")).andExpect(status().isOk());
        mvc.perform(get(list).with(BookingApiTest.as("st-assigned", "business"))).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/control/partners/" + partner + "/member-audit").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].action").value("SPECIALIST_UNLINKED"));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void staffMayCallTheCustomerOnlyOfTheirAssignedBooking() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(19);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        UUID assigned = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :i").param("i", job.id()).query(UUID.class).single();
        member("call-own", partner, "STAFF");
        member("call-other", partner, "STAFF");
        member("call-viewer", partner, "VIEWER");
        jdbc.sql("UPDATE partner_member SET specialist_id = :i WHERE subject = 'call-own'").param("i", assigned).update();
        String call = "/api/v1/partner/booking-requests/" + job.id() + "/call";
        mvc.perform(post(call).with(BookingApiTest.as("call-own", "business"))).andExpect(status().isOk());
        mvc.perform(post(call).with(BookingApiTest.as("call-other", "business"))).andExpect(status().isNotFound());
        mvc.perform(post(call).with(BookingApiTest.as("call-viewer", "business")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        mvc.perform(post(call).with(BookingApiTest.as(job.business(), "business"))).andExpect(status().isOk());
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void staffSeesOnlyDisputesOfTheirAssignedBookings() throws Exception {
        var f = new JobFlow(mvc);
        JobFlow.Job job = f.jobAtArrived(32);
        f.finish(job);
        mvc.perform(post("/api/v1/booking-requests/" + job.id() + "/disputes").with(BookingApiTest.as(job.client(), "consumer"))
                .contentType("application/json").content("{\"reason\":\"quality\",\"description\":\"Розетка не работает\"}")).andExpect(status().isCreated());
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business()).query(UUID.class).single();
        UUID assigned = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :i").param("i", job.id()).query(UUID.class).single();
        member("disp-own", partner, "STAFF");
        member("disp-other", partner, "STAFF");
        jdbc.sql("UPDATE partner_member SET specialist_id = :i WHERE subject = 'disp-own'").param("i", assigned).update();
        String thread = "/api/v1/partner/booking-requests/" + job.id() + "/disputes";
        mvc.perform(get("/api/v1/partner/disputes").with(BookingApiTest.as("disp-own", "business"))).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/partner/disputes").with(BookingApiTest.as("disp-other", "business"))).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/partner/disputes").with(BookingApiTest.as(job.business(), "business"))).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get(thread).with(BookingApiTest.as("disp-own", "business"))).andExpect(status().isOk());
        mvc.perform(get(thread).with(BookingApiTest.as("disp-other", "business"))).andExpect(status().isNotFound());
    }
}
