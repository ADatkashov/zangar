package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.RequestBuilder;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/**
 * Partner security matrix (ADR 015): OWNER, MANAGER, STAFF and VIEWER against the Business write endpoints. A role without the
 * permission gets 403 {@code insufficient_role} before the resource is looked up; a caller of another tenant gets 404 and
 * never learns the resource exists. The STAFF member here is not linked to the booking's specialist.
 */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class PartnerSecurityMatrixTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String JSON = "application/json";

    private record Tenant(JobFlow.Job job, UUID partner, UUID offer, String manager, String staff, String viewer) {
        String owner() { return job.business(); }
    }

    private void member(String subject, UUID partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                .param("s", subject).param("p", partner).param("r", role).update();
    }

    private Tenant tenant(int day) throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(day);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", job.business()).query(UUID.class).single();
        UUID offer = jdbc.sql("SELECT id FROM service_offer WHERE partner_id = :p LIMIT 1").param("p", partner).query(UUID.class).single();
        String u = BookingApiTest.uid();
        Tenant t = new Tenant(job, partner, offer, "mgr-" + u, "stf-" + u, "vwr-" + u);
        member(t.manager(), partner, "MANAGER");
        member(t.staff(), partner, "STAFF");
        member(t.viewer(), partner, "VIEWER");
        return t;
    }

    private MockHttpServletRequestBuilder call(MockHttpServletRequestBuilder b, String who) {
        return (MockHttpServletRequestBuilder) b.with(BookingApiTest.as(who, "business")).contentType(JSON);
    }

    private void denied(RequestBuilder r) throws Exception {
        mvc.perform(r).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void serviceLifecycleWritesAreOwnerAndManagerOnly() throws Exception {
        Tenant t = tenant(40);
        String base = "/api/v1/partner/services/" + t.offer();
        String addons = "{\"items\":[{\"title\":\"Доп\",\"price\":500}]}";
        for (String who : new String[] {t.staff(), t.viewer()}) {
            denied(call(post(base + "/archive"), who));
            denied(call(post(base + "/restore"), who));
            denied(call(put(base + "/addons").content(addons), who));
        }
        for (String who : new String[] {t.owner(), t.manager()}) {
            mvc.perform(call(post(base + "/archive"), who)).andExpect(status().isOk());
            mvc.perform(call(post(base + "/restore"), who)).andExpect(status().isOk());
            mvc.perform(call(put(base + "/addons").content(addons), who)).andExpect(status().isOk());
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void serviceAnalyticsIsClosedToStaffOnly() throws Exception {
        Tenant t = tenant(41);
        String path = "/api/v1/partner/services/" + t.offer() + "/analytics?days=30";
        for (String who : new String[] {t.owner(), t.manager(), t.viewer()}) {
            mvc.perform(call(get(path), who)).andExpect(status().isOk());
        }
        denied(call(get(path), t.staff()));
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void completeIsOwnerAndManagerOnly() throws Exception {
        Tenant t = tenant(42);
        String path = "/api/v1/partner/booking-requests/" + t.job().id() + "/complete";
        String body = "{\"reason\":\"Работа выполнена\"}";
        for (String who : new String[] {t.staff(), t.viewer()}) {
            denied(call(post(path).content(body), who));
        }
        // OWNER and MANAGER pass the role gate; an unknown booking then answers 404 (nothing is completed here).
        for (String who : new String[] {t.owner(), t.manager()}) {
            mvc.perform(call(post("/api/v1/partner/booking-requests/" + UUID.randomUUID() + "/complete").content(body), who))
                    .andExpect(status().isNotFound());
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void workReportAndEstimatesFollowTheRole() throws Exception {
        Tenant t = tenant(43);
        String b = "/api/v1/partner/booking-requests/" + t.job().id();
        String stage = "{\"title\":\"Этап\"}";
        String estimate = "{\"title\":\"Смета\",\"amountTenge\":1000}";
        // Reading: OWNER, MANAGER and VIEWER see the company's bookings; an unlinked STAFF member sees none of them (404).
        for (String who : new String[] {t.owner(), t.manager(), t.viewer()}) {
            mvc.perform(call(get(b + "/work-report"), who)).andExpect(status().isOk());
            mvc.perform(call(get(b + "/estimates"), who)).andExpect(status().isOk());
        }
        mvc.perform(call(get(b + "/work-report"), t.staff())).andExpect(status().isNotFound());
        mvc.perform(call(get(b + "/estimates"), t.staff())).andExpect(status().isNotFound());
        // Writing: VIEWER is refused outright, unlinked STAFF may touch only assigned bookings (404), OWNER and MANAGER pass.
        String missing = UUID.randomUUID().toString();
        denied(call(post(b + "/stages").content(stage), t.viewer()));
        denied(call(patch(b + "/stages/" + missing).content("{\"status\":\"done\"}"), t.viewer()));
        denied(call(put(b + "/master-comment").content("{\"comment\":\"x\"}"), t.viewer()));
        denied(call(put(b + "/estimates/" + missing).content(estimate), t.viewer()));
        mvc.perform(call(post(b + "/stages").content(stage), t.staff())).andExpect(status().isNotFound());
        mvc.perform(call(put(b + "/master-comment").content("{\"comment\":\"x\"}"), t.staff())).andExpect(status().isNotFound());
        mvc.perform(call(put(b + "/estimates/" + missing).content(estimate), t.staff())).andExpect(status().isNotFound());
        for (String who : new String[] {t.owner(), t.manager()}) {
            mvc.perform(call(post(b + "/stages").content(stage).header("Idempotency-Key", "k-" + BookingApiTest.uid()), who))
                    .andExpect(status().isCreated());
            mvc.perform(call(put(b + "/master-comment").content("{\"comment\":\"ok\"}"), who)).andExpect(status().isOk());
        }
    }

    @Test
    @org.springframework.transaction.annotation.Transactional
    void anotherTenantNeverSeesTheResource() throws Exception {
        Tenant a = tenant(44);
        Tenant other = tenant(45);
        String svc = "/api/v1/partner/services/" + a.offer();
        String b = "/api/v1/partner/booking-requests/" + a.job().id();
        // Every role of tenant B, the owner included, gets 404 (or the role 403) and never a view of tenant A's data.
        for (String who : new String[] {other.owner(), other.manager()}) {
            mvc.perform(call(post(svc + "/archive"), who)).andExpect(status().isNotFound());
            mvc.perform(call(post(svc + "/restore"), who)).andExpect(status().isNotFound());
            mvc.perform(call(put(svc + "/addons").content("{\"items\":[]}"), who)).andExpect(status().isNotFound());
            mvc.perform(call(get(svc + "/analytics"), who)).andExpect(status().isNotFound());
            mvc.perform(call(post(b + "/complete").content("{\"reason\":\"x\"}"), who)).andExpect(status().isNotFound());
            mvc.perform(call(get(b + "/work-report"), who)).andExpect(status().isNotFound());
            mvc.perform(call(post(b + "/stages").content("{\"title\":\"x\"}"), who)).andExpect(status().isNotFound());
            mvc.perform(call(get(b + "/estimates"), who)).andExpect(status().isNotFound());
        }
        mvc.perform(call(get(svc + "/analytics"), other.viewer())).andExpect(status().isNotFound());
        mvc.perform(call(get(b + "/work-report"), other.viewer())).andExpect(status().isNotFound());
        // Tenant A is untouched.
        mvc.perform(call(get(svc + "/analytics"), a.owner())).andExpect(status().isOk());
    }
}
