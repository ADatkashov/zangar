package com.zangar.homeservices;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** D6 / ref 28: the company completes an order in progress (owner or a role holding BOOKINGS_COMPLETE) with a mandatory reason. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class BusinessCompleteApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    private static final String REASON = "{\"reason\":\"Мастер закончил, заказчик на связи\"}";

    private JobFlow.Job inProgress(int day) throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(day);
        mvc.perform(post("/api/v1/pro/jobs/" + job.id() + "/start").with(BookingApiTest.as(job.pro(), "pro"))).andExpect(status().isOk());
        JobFlow.agreePrice(mvc, job.pro(), job.client(), job.id());
        return job;
    }

    private org.springframework.test.web.servlet.ResultActions complete(String who, UUID id, String body) throws Exception {
        return mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/complete").with(BookingApiTest.as(who, "business"))
                .contentType("application/json").content(body));
    }

    private void member(String subject, UUID partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)").param("s", subject).param("p", partner).param("r", role).update();
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void ownerCompletesWithReasonAndAuditsIt() throws Exception {
        JobFlow.Job job = inProgress(40);
        complete(job.business(), job.id(), REASON).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("completed"));
        List<String> rows = jdbc.sql("SELECT actor_role || '|' || actor_subject || '|' || from_status || '|' || to_status || '|' || detail FROM booking_event WHERE booking_id = :b AND action = 'complete'")
                .param("b", job.id()).query(String.class).list();
        assertThat(rows).containsExactly("business|" + job.business() + "|in_progress|completed|Мастер закончил, заказчик на связи");
        // the customer follow-up is the same as after a Pro completion
        mvc.perform(post("/api/v1/booking-requests/" + job.id() + "/confirm-completion").with(BookingApiTest.as(job.client(), "consumer"))).andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT completed_at IS NOT NULL FROM booking_request WHERE id = :b").param("b", job.id()).query(Boolean.class).single()).isTrue();
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void replayIsIdempotentAndWritesNoSecondEvent() throws Exception {
        JobFlow.Job job = inProgress(41);
        complete(job.business(), job.id(), REASON).andExpect(status().isOk());
        complete(job.business(), job.id(), REASON).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("completed"));
        assertThat(jdbc.sql("SELECT count(*) FROM booking_event WHERE booking_id = :b AND action = 'complete'").param("b", job.id()).query(Long.class).single()).isEqualTo(1L);
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void wrongStatusIsConflictAndAlreadyProCompletedIsNotAReplay() throws Exception {
        JobFlow.Job arrived = new JobFlow(mvc).jobAtArrived(42);
        complete(arrived.business(), arrived.id(), REASON).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        JobFlow.Job done = inProgress(43);
        mvc.perform(post("/api/v1/pro/jobs/" + done.id() + "/complete").with(BookingApiTest.as(done.pro(), "pro"))).andExpect(status().isOk());
        complete(done.business(), done.id(), REASON).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void reasonIsMandatoryAndBounded() throws Exception {
        JobFlow.Job job = inProgress(44);
        complete(job.business(), job.id(), "{}").andExpect(status().isBadRequest());
        complete(job.business(), job.id(), "{\"reason\":\"   \"}").andExpect(status().isBadRequest());
        complete(job.business(), job.id(), "{\"reason\":\"" + "x".repeat(241) + "\"}").andExpect(status().isBadRequest());
        assertThat(jdbc.sql("SELECT status FROM booking_request WHERE id = :b").param("b", job.id()).query(String.class).single()).isEqualTo("in_progress");
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void anotherTenantSeesNotFound() throws Exception {
        JobFlow.Job job = inProgress(45);
        JobFlow.Job other = new JobFlow(mvc).jobAtArrived(46);
        complete(other.business(), job.id(), REASON).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("booking_not_found"));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void onlyRolesHoldingThePermissionMayComplete() throws Exception {
        JobFlow.Job job = inProgress(47);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business()).query(UUID.class).single();
        member("bc-staff", partner, "STAFF");
        member("bc-viewer", partner, "VIEWER");
        member("bc-manager", partner, "MANAGER");
        for (String denied : new String[] {"bc-staff", "bc-viewer"}) {
            complete(denied, job.id(), REASON).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        }
        complete("bc-nobody", job.id(), REASON).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        complete("bc-manager", job.id(), REASON).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + job.id() + "/complete").with(BookingApiTest.as(job.client(), "consumer"))
                .contentType("application/json").content(REASON)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/partner/booking-requests/" + job.id() + "/events").with(BookingApiTest.as(job.business(), "business")))
                .andExpect(jsonPath("$[?(@.action=='complete')].actorRole").value("business"));
    }
}
