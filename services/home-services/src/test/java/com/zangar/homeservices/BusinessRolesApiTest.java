package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** ADR 015, step 1: the role of a member decides who may read the company's finance; the default role keeps today's access. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class BusinessRolesApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    private void member(String subject, UUID partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                .param("s", subject).param("p", partner).param("r", role).update();
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void financeFollowsTheMemberRole() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(34);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        String ownerRole = jdbc.sql("SELECT role FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(String.class).single();
        org.assertj.core.api.Assertions.assertThat(ownerRole).isEqualTo("OWNER"); // default keeps today's full access

        member("role-manager", partner, "MANAGER");
        member("role-staff", partner, "STAFF");
        member("role-viewer", partner, "VIEWER");

        for (String path : new String[] {"/api/v1/partner/finance/summary",
                "/api/v1/partner/finance/report?from=2026-01-01&to=2026-12-31"}) {
            mvc.perform(get(path).with(BookingApiTest.as(job.business(), "business"))).andExpect(status().isOk());
            mvc.perform(get(path).with(BookingApiTest.as("role-manager", "business"))).andExpect(status().isOk());
            for (String denied : new String[] {"role-staff", "role-viewer"}) {
                mvc.perform(get(path).with(BookingApiTest.as(denied, "business")))
                        .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
            }
            mvc.perform(get(path).with(BookingApiTest.as("role-nobody", "business")))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void offersAndScheduleFollowTheMemberRole() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(35);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        member("role-manager2", partner, "MANAGER");
        member("role-staff2", partner, "STAFF");
        member("role-viewer2", partner, "VIEWER");

        // Reading offers, schedule and specialists is open to every role of the company.
        for (String who : new String[] {job.business(), "role-manager2", "role-staff2", "role-viewer2"}) {
            for (String path : new String[] {"/api/v1/partner/services", "/api/v1/partner/schedule", "/api/v1/partner/specialists"}) {
                mvc.perform(get(path).with(BookingApiTest.as(who, "business"))).andExpect(status().isOk());
            }
        }
        // Changing offers is for OWNER and MANAGER: STAFF and VIEWER are refused before the offer is even looked up.
        String missing = "/api/v1/partner/services/" + UUID.randomUUID() + "/deactivate";
        for (String denied : new String[] {"role-staff2", "role-viewer2"}) {
            mvc.perform(post(missing).with(BookingApiTest.as(denied, "business")))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        }
        for (String allowed : new String[] {job.business(), "role-manager2"}) {
            mvc.perform(post(missing).with(BookingApiTest.as(allowed, "business"))).andExpect(status().isNotFound());
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void bookingsAndDisputesFollowTheMemberRole() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(36);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        member("role-manager3", partner, "MANAGER");
        member("role-staff3", partner, "STAFF");
        member("role-viewer3", partner, "VIEWER");

        // Every role of the company may read bookings and disputes.
        for (String who : new String[] {job.business(), "role-manager3", "role-staff3", "role-viewer3"}) {
            for (String path : new String[] {"/api/v1/partner/booking-requests", "/api/v1/partner/disputes"}) {
                mvc.perform(get(path).with(BookingApiTest.as(who, "business"))).andExpect(status().isOk());
            }
        }
        // Deciding on a booking is for OWNER and MANAGER; STAFF (assigned-only is a later step) and VIEWER are refused.
        String missing = "/api/v1/partner/booking-requests/" + UUID.randomUUID() + "/confirm";
        for (String denied : new String[] {"role-staff3", "role-viewer3"}) {
            mvc.perform(post(missing).with(BookingApiTest.as(denied, "business")))
                    .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        }
        for (String allowed : new String[] {job.business(), "role-manager3"}) {
            mvc.perform(post(missing).with(BookingApiTest.as(allowed, "business"))).andExpect(status().isNotFound());
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void unknownRoleIsRejectedByTheDatabase() {
        UUID partner = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, 'Role test')").param("id", partner).update();
        org.assertj.core.api.Assertions.assertThatThrownBy(() -> member("bad-role", partner, "GOD"))
                .isInstanceOf(Exception.class);
    }
}
