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
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Work stages, master comment and estimate revision (refs 24/25) against real PostgreSQL: roles, tenant isolation, states, idempotency, audit. */
@SpringBootTest
@AutoConfigureMockMvc
class WorkReportApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private static org.springframework.test.web.servlet.request.RequestPostProcessor biz(String s) { return BookingApiTest.as(s, "business"); }
    private static org.springframework.test.web.servlet.request.RequestPostProcessor pro(String s) { return BookingApiTest.as(s, "pro"); }
    private static org.springframework.test.web.servlet.request.RequestPostProcessor client(String s) { return BookingApiTest.as(s, "consumer"); }

    private void member(String subject, UUID partner, String role) {
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)").param("s", subject).param("p", partner).param("r", role).update();
    }

    private UUID addStage(JobFlow.Job j, String title, int expected) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/stages").with(pro(j.pro())).contentType("application/json")
                .content("{\"title\":\"" + title + "\"}")).andExpect(status().is(expected)).andReturn();
        return expected == 201 ? UUID.fromString(body(r).get("id").asString()) : null;
    }

    private int events(JobFlow.Job j, String action) {
        return jdbc.sql("SELECT count(*) FROM booking_event WHERE booking_id = :b AND action = :a").param("b", j.id()).param("a", action).query(Integer.class).single();
    }

    @Test void stagesProgressForwardAndAreVisibleToProBusinessAndCustomerWithAudit() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(40);
        UUID s1 = addStage(j, "Демонтаж старой розетки", 201);
        UUID s2 = addStage(j, "Монтаж новой", 201);
        String path = "/api/v1/pro/jobs/" + j.id() + "/stages/" + s1;
        mvc.perform(patch(path).with(pro(j.pro())).contentType("application/json").content("{\"status\":\"in_progress\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("in_progress")).andExpect(jsonPath("$.startedAt").isNotEmpty());
        // repeating the same move is an idempotent no-op (no second audit row)
        mvc.perform(patch(path).with(pro(j.pro())).contentType("application/json").content("{\"status\":\"in_progress\"}")).andExpect(status().isOk());
        assertThat(events(j, "stage_started")).isEqualTo(1);
        mvc.perform(patch(path).with(pro(j.pro())).contentType("application/json").content("{\"status\":\"done\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("done")).andExpect(jsonPath("$.doneAt").isNotEmpty());
        // never backwards, and a finished stage cannot be renamed
        mvc.perform(patch(path).with(pro(j.pro())).contentType("application/json").content("{\"status\":\"pending\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(patch(path).with(pro(j.pro())).contentType("application/json").content("{\"title\":\"Другое\"}")).andExpect(status().isConflict());
        // the company moves the second stage; the customer reads the whole report
        mvc.perform(patch("/api/v1/partner/booking-requests/" + j.id() + "/stages/" + s2).with(biz(j.business()))
                .contentType("application/json").content("{\"status\":\"in_progress\"}")).andExpect(status().isOk());
        for (var r : new String[][] {{"/api/v1/partner/booking-requests/", "b"}, {"/api/v1/booking-requests/", "c"}}) {
            mvc.perform(get(r[0] + j.id() + "/work-report").with(r[1].equals("b") ? biz(j.business()) : client(j.client())))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.stages.length()").value(2))
                    .andExpect(jsonPath("$.stages[0].title").value("Демонтаж старой розетки")).andExpect(jsonPath("$.stages[0].status").value("done"))
                    .andExpect(jsonPath("$.stages[1].status").value("in_progress")).andExpect(jsonPath("$.masterComment").doesNotExist());
        }
        assertThat(events(j, "stage_added")).isEqualTo(2);
        assertThat(events(j, "stage_done")).isEqualTo(1);
    }

    @Test void addStageIsIdempotentPerKeyAndLimited() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(41);
        String url = "/api/v1/pro/jobs/" + j.id() + "/stages";
        UUID first = UUID.fromString(body(mvc.perform(post(url).with(pro(j.pro())).header("Idempotency-Key", "same-key").contentType("application/json")
                .content("{\"title\":\"Этап\"}")).andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID replay = UUID.fromString(body(mvc.perform(post(url).with(pro(j.pro())).header("Idempotency-Key", "same-key").contentType("application/json")
                .content("{\"title\":\"Этап\"}")).andExpect(status().isCreated()).andReturn()).get("id").asString());
        assertThat(replay).isEqualTo(first);
        for (int i = 2; i <= 12; i++) addStage(j, "Этап " + i, 201);
        addStage(j, "Лишний", 409);
        assertThat(jdbc.sql("SELECT count(*) FROM order_stage WHERE booking_id = :b").param("b", j.id()).query(Integer.class).single()).isEqualTo(12);
    }

    @Test void validationAndStateGuardsOnStagesAndComment() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(42);
        addStage(j, "", 400);
        addStage(j, "x".repeat(81), 400);
        addStage(j, "   ", 400);
        UUID s = addStage(j, "Этап", 201);
        String path = "/api/v1/pro/jobs/" + j.id() + "/stages/";
        mvc.perform(patch(path + s).with(pro(j.pro())).contentType("application/json").content("{}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(patch(path + s).with(pro(j.pro())).contentType("application/json").content("{\"status\":\"bogus\"}")).andExpect(status().isBadRequest());
        mvc.perform(patch(path + UUID.randomUUID()).with(pro(j.pro())).contentType("application/json").content("{\"status\":\"done\"}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("stage_not_found"));
        mvc.perform(put("/api/v1/pro/jobs/" + j.id() + "/master-comment").with(pro(j.pro())).contentType("application/json").content("{\"comment\":\"\"}"))
                .andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/pro/jobs/" + j.id() + "/master-comment").with(pro(j.pro())).contentType("application/json")
                .content("{\"comment\":\"Нужна сверловка бетона\"}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.comment").value("Нужна сверловка бетона")).andExpect(jsonPath("$.updatedBy").value("pro"));
        // replacing the comment keeps one row and audits both writes
        mvc.perform(put("/api/v1/partner/booking-requests/" + j.id() + "/master-comment").with(biz(j.business())).contentType("application/json")
                .content("{\"comment\":\"Согласовано с клиентом\"}")).andExpect(status().isOk()).andExpect(jsonPath("$.updatedBy").value("business"));
        mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/work-report").with(client(j.client())))
                .andExpect(jsonPath("$.masterComment.comment").value("Согласовано с клиентом"));
        assertThat(events(j, "master_comment")).isEqualTo(2);
        // once the job is completed nothing changes any more (reads stay)
        new JobFlow(mvc).finish(j);
        addStage(j, "Поздно", 409);
        mvc.perform(patch(path + s).with(pro(j.pro())).contentType("application/json").content("{\"status\":\"done\"}")).andExpect(status().isConflict());
        mvc.perform(put("/api/v1/pro/jobs/" + j.id() + "/master-comment").with(pro(j.pro())).contentType("application/json").content("{\"comment\":\"Новый\"}"))
                .andExpect(status().isConflict());
        mvc.perform(get("/api/v1/pro/jobs/" + j.id() + "/work-report").with(pro(j.pro()))).andExpect(status().isOk()).andExpect(jsonPath("$.stages.length()").value(1));
    }

    @Test void otherTenantsAndWrongRolesAreRefused() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(43);
        JobFlow.Job other = new JobFlow(mvc).jobAtArrived(44);
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", j.business()).query(UUID.class).single();
        String u = BookingApiTest.uid(), mgr = "wr-manager-" + u, viewer = "wr-viewer-" + u, staff = "wr-staff-" + u;
        member(mgr, partner, "MANAGER");
        member(viewer, partner, "VIEWER");
        member(staff, partner, "STAFF"); // not linked to the assigned specialist
        String stages = "/api/v1/partner/booking-requests/" + j.id() + "/stages";
        String json = "{\"title\":\"Этап\"}";
        mvc.perform(post(stages).with(biz(mgr)).contentType("application/json").content(json)).andExpect(status().isCreated());
        mvc.perform(post(stages).with(biz(viewer)).contentType("application/json").content(json))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("insufficient_role"));
        mvc.perform(post(stages).with(biz(staff)).contentType("application/json").content(json)).andExpect(status().isNotFound());
        mvc.perform(post(stages).with(biz("wr-nobody")).contentType("application/json").content(json))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("not_a_partner"));
        // another tenant and another specialist cannot see or write this order
        mvc.perform(post(stages).with(biz(other.business())).contentType("application/json").content(json)).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/work-report").with(biz(other.business()))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/stages").with(pro(other.pro())).contentType("application/json").content(json)).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/work-report").with(client(other.client()))).andExpect(status().isNotFound());
        // wrong token role: a consumer cannot write; the viewer role may read
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/stages").with(client(j.client())).contentType("application/json").content(json)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/work-report").with(biz(viewer))).andExpect(status().isOk());
    }

    private static final String LINES = """
            {"title":"Замена розетки","amountTenge":%d,"note":"пересчитано","lines":[
              {"kind":"service","title":"Работа","qty":1,"unit":"усл","unitPriceTenge":%d},
              {"kind":"material","title":"Розетка","qty":2,"unit":"шт","unitPriceTenge":%d}]}""";

    private UUID propose(JobFlow.Job j) throws Exception {
        return UUID.fromString(body(mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(pro(j.pro())).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Замена розетки\",\"amountTenge\":12000}")).andExpect(status().isCreated()).andReturn()).get("id").asString());
    }

    @Test void openEstimateCanBeRevisedByProAndBusinessAndTheCustomerSeesTheNewRevision() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(45);
        UUID e = propose(j);
        String pro = "/api/v1/pro/jobs/" + j.id() + "/estimates/" + e, biz = "/api/v1/partner/booking-requests/" + j.id() + "/estimates/" + e;
        mvc.perform(put(pro).with(pro(j.pro())).contentType("application/json").content(LINES.formatted(15000, 9000, 3000)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.revision").value(2)).andExpect(jsonPath("$.amountTenge").value(15000))
                .andExpect(jsonPath("$.lines.length()").value(2)).andExpect(jsonPath("$.revisedAt").isNotEmpty()).andExpect(jsonPath("$.status").value("proposed"));
        mvc.perform(put(biz).with(biz(j.business())).contentType("application/json").content(LINES.formatted(16000, 10000, 3000)))
                .andExpect(status().isOk()).andExpect(jsonPath("$.revision").value(3)).andExpect(jsonPath("$.amountTenge").value(16000));
        mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/estimates").with(client(j.client())))
                .andExpect(jsonPath("$[0].revision").value(3)).andExpect(jsonPath("$[0].amountTenge").value(16000)).andExpect(jsonPath("$[0].lines.length()").value(2));
        assertThat(events(j, "estimate_revised")).isEqualTo(2);
        // a customer who looked at revision 2 cannot approve it blindly: 409 estimate_revised; revision 3 passes
        String approve = "/api/v1/booking-requests/" + j.id() + "/estimates/" + e + "/approve";
        mvc.perform(post(approve + "?revision=2").with(client(j.client()))).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("estimate_revised"));
        mvc.perform(post(approve).with(client(j.client()))).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("estimate_revised"));
        mvc.perform(post(approve + "?revision=3").with(client(j.client()))).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("approved"));
        // an approved price is final
        mvc.perform(put(pro).with(pro(j.pro())).contentType("application/json").content(LINES.formatted(15000, 9000, 3000)))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
    }

    @Test void estimateRevisionKeepsPriceIntegrityAndAccessRules() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(46);
        JobFlow.Job other = new JobFlow(mvc).jobAtArrived(47);
        UUID e = propose(j);
        String pro = "/api/v1/pro/jobs/" + j.id() + "/estimates/" + e, biz = "/api/v1/partner/booking-requests/" + j.id() + "/estimates/" + e;
        // the announced amount must equal the lines; an out-of-range amount is a validation error
        mvc.perform(put(pro).with(pro(j.pro())).contentType("application/json").content(LINES.formatted(99999, 9000, 3000)))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("estimate_amount_mismatch"));
        mvc.perform(put(pro).with(pro(j.pro())).contentType("application/json").content("{\"title\":\"x\",\"amountTenge\":0}")).andExpect(status().isBadRequest());
        mvc.perform(put(pro).with(pro(j.pro())).contentType("application/json").content("{\"title\":\"\",\"amountTenge\":100}")).andExpect(status().isBadRequest());
        assertThat(jdbc.sql("SELECT revision FROM estimate WHERE id = :e").param("e", e).query(Integer.class).single()).isEqualTo(1);
        String ok = "{\"title\":\"Замена\",\"amountTenge\":13000}";
        mvc.perform(put(pro).with(pro(other.pro())).contentType("application/json").content(ok)).andExpect(status().isNotFound());
        mvc.perform(put(biz).with(biz(other.business())).contentType("application/json").content(ok)).andExpect(status().isNotFound());
        mvc.perform(put(pro).with(client(j.client())).contentType("application/json").content(ok)).andExpect(status().isForbidden());
        mvc.perform(put("/api/v1/pro/jobs/" + j.id() + "/estimates/" + UUID.randomUUID()).with(pro(j.pro())).contentType("application/json").content(ok))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("estimate_not_found"));
        UUID partner = jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :s").param("s", j.business()).query(UUID.class).single();
        String ev = "er-viewer-" + BookingApiTest.uid();
        member(ev, partner, "VIEWER");
        mvc.perform(put(biz).with(biz(ev)).contentType("application/json").content(ok)).andExpect(status().isForbidden());
        // lines may be dropped (single-amount form); a withdrawn estimate cannot be revised
        mvc.perform(put(biz).with(biz(j.business())).contentType("application/json").content(ok)).andExpect(status().isOk())
                .andExpect(jsonPath("$.lines.length()").value(0)).andExpect(jsonPath("$.amountTenge").value(13000));
        mvc.perform(post(pro + "/withdraw").with(pro(j.pro()))).andExpect(status().isOk());
        mvc.perform(put(pro).with(pro(j.pro())).contentType("application/json").content(ok)).andExpect(status().isConflict());
    }
}
