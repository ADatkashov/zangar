package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** ADR 015, step 1: the role of a member decides who may read the company's finance; the default role keeps today's access. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class BusinessRolesApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;
    @Autowired com.zangar.homeservices.notifications.infrastructure.NotificationOutboxRepository outbox;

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

        // Statistics stay readable for VIEWER, without the money.
        UUID offer = jdbc.sql("SELECT id FROM service_offer WHERE partner_id = :p LIMIT 1").param("p", partner)
                .query(UUID.class).single();
        for (String path : new String[] {"/api/v1/partner/team-stats?from=2026-01-01&to=2026-12-31",
                "/api/v1/partner/services/" + offer + "/analytics"}) {
            mvc.perform(get(path).with(BookingApiTest.as("role-manager", "business")))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.revenueTenge").isNumber());
            mvc.perform(get(path).with(BookingApiTest.as("role-viewer", "business")))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.revenueTenge").value(org.hamcrest.Matchers.nullValue()));
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void legalAndContactDetailsFollowTheMemberRole() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(37);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        jdbc.sql("""
                INSERT INTO business_application(id, subject, status, official_name, sector, trade_name, description,
                                                 city, address, phone, whatsapp, partner_id)
                VALUES (gen_random_uuid(), :s, 'ACTIVE', 'TOO Legal', 'repair', 'Legal Trade', 'About us',
                        (SELECT slug FROM city WHERE active ORDER BY slug LIMIT 1), 'Abaya 1', '+77010000000', '+77010000001', :p)
                """).param("s", "applicant-" + partner).param("p", partner).update();
        member("role-manager-p", partner, "MANAGER");
        member("role-staff-p", partner, "STAFF");
        member("role-viewer-p", partner, "VIEWER");

        String[] hidden = {"legalName", "description", "address", "phone", "whatsapp"};
        for (String full : new String[] {job.business(), "role-manager-p"}) {
            var response = mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as(full, "business")))
                    .andExpect(status().isOk());
            for (String field : hidden) response.andExpect(jsonPath("$." + field).isNotEmpty());
        }
        for (String limited : new String[] {"role-staff-p", "role-viewer-p"}) {
            var response = mvc.perform(get("/api/v1/partner/profile").with(BookingApiTest.as(limited, "business")))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.tradeName").isNotEmpty())
                    .andExpect(jsonPath("$.city").isNotEmpty()).andExpect(jsonPath("$.sector").value("repair"))
                    .andExpect(jsonPath("$.status").isNotEmpty());
            for (String field : hidden) response.andExpect(jsonPath("$." + field).value(org.hamcrest.Matchers.nullValue()));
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
    void openBookingsSurviveTheListCapAndStaffGetTheirOwn() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(37);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        UUID specialist = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :id").param("id", job.id())
                .query(UUID.class).single();
        member("role-staff4", partner, "STAFF");
        jdbc.sql("UPDATE partner_member SET specialist_id = :sp WHERE subject = 'role-staff4'").param("sp", specialist).update();
        // 205 older finished, urgent visits of another assignment: more than the list returns
        jdbc.sql("""
                INSERT INTO booking_request
                SELECT (jsonb_populate_record(b, jsonb_build_object('id', gen_random_uuid(), 'status', 'completed', 'urgent', true,
                    'specialist_id', NULL, 'idempotency_key', 'old-' || n, 'order_number', 'OLD-' || n,
                    'slot_start', b.slot_start - n * interval '1 day'))).*
                FROM booking_request b CROSS JOIN generate_series(1, 205) n WHERE b.id = :id""")
                .param("id", job.id()).update();

        for (String who : new String[] {job.business(), "role-staff4"}) {
            mvc.perform(get("/api/v1/partner/booking-requests").with(BookingApiTest.as(who, "business")))
                    .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").value(job.id().toString()))
                    .andExpect(jsonPath("$.length()").value(who.equals("role-staff4") ? 1 : 200));
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void staffNotificationsCoverOnlyAssignedBookings() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job job = flow.jobAtArrived(38);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business())
                .query(UUID.class).single();
        UUID specialist = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :id").param("id", job.id())
                .query(UUID.class).single();
        member("push-staff-linked", partner, "STAFF");
        member("push-staff-unlinked", partner, "STAFF");
        jdbc.sql("UPDATE partner_member SET specialist_id = :sp WHERE subject = 'push-staff-linked'").param("sp", specialist).update();
        for (String who : new String[] {job.business(), "push-staff-linked", "push-staff-unlinked"}) {
            jdbc.sql("""
                    INSERT INTO notification_device(id,subject,app,installation_id,token,locale,updated_at)
                    VALUES (gen_random_uuid(), :s, 'business', gen_random_uuid(), :t, 'ru', current_timestamp)""").param("s", who).param("t", who.repeat(8)).update();
        }

        flow.finish(job); // two more events made by the specialist

        for (String who : new String[] {job.business(), "push-staff-linked", "push-staff-unlinked"}) {
            boolean sees = !who.equals("push-staff-unlinked");
            var feed = mvc.perform(get("/api/v1/partner/notifications").with(BookingApiTest.as(who, "business")))
                    .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
            org.assertj.core.api.Assertions.assertThat(BookingApiTest.JSON.readTree(feed).get("items").size() > 0).as(who).isEqualTo(sees);
            var queued = jdbc.sql("SELECT id FROM notification_outbox WHERE subject = :s").param("s", who).query(UUID.class).list();
            org.assertj.core.api.Assertions.assertThat(queued).as(who).isNotEmpty();
            // the delivery-time re-check decides what is actually sent
            org.assertj.core.api.Assertions.assertThat(queued.stream().anyMatch(id -> outbox.recipient(id).isPresent())).as(who).isEqualTo(sees);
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
