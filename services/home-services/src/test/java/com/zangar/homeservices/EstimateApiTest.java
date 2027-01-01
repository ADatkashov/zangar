package com.zangar.homeservices;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Estimates, extra work and price approval against real PostgreSQL: roles, ownership, tenant isolation, concurrency, completion guard. */
@SpringBootTest
@AutoConfigureMockMvc
class EstimateApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;
    private static String uid() { return BookingApiTest.uid(); }

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private record Job(String business, String pro, String client, UUID id) {}

    /** A real order driven through the API up to `arrived`. */
    private Job jobAtArrived(int day) throws Exception {
        String biz = "biz-" + uid(), pro = "pro-" + uid(), client = "c-" + uid();
        UUID partner = UUID.fromString(body(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"E " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID spec = UUID.fromString(body(mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists").with(BookingApiTest.control())
                .contentType("application/json").content("{\"name\":\"М " + pro + "\",\"memberSubject\":\"" + pro + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID offer = UUID.fromString(body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("""
                        {"city":"almaty","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}"""))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        UUID id = UUID.fromString(body(mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid())
                .contentType("application/json").content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"x"}""".formatted(offer, BookingApiTest.slot(day, 10))))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/assign").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"specialistId\":\"" + spec + "\"}")).andExpect(status().isOk());
        for (String a : List.of("accept", "depart", "arrive")) pro(pro, a, id, 200);
        return new Job(biz, pro, client, id);
    }

    private void pro(String sub, String action, UUID id, int expected) throws Exception {
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/" + action).with(BookingApiTest.as(sub, "pro"))).andExpect(status().is(expected));
    }

    private MvcResult propose(Job j, String json, int expected) throws Exception {
        return mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json").content(json))
                .andExpect(status().is(expected)).andReturn();
    }

    private static final String EST = "{\"kind\":\"estimate\",\"title\":\"Замена розетки\",\"amountTenge\":12000,\"note\":\"2 шт\"}";

    @Test void priceApprovalFlowEndsInCompletionWithFullAudit() throws Exception {
        Job j = jobAtArrived(10);
        UUID eid = UUID.fromString(body(propose(j, EST, 201)).get("id").asString());
        mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/estimates").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].status").value("proposed")).andExpect(jsonPath("$[0].amountTenge").value(12000));
        pro(j.pro(), "start", j.id(), 200);
        pro(j.pro(), "complete", j.id(), 409);   // the customer has not decided: completion is blocked
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(jsonPath("$.code").value("estimate_pending"));
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + eid + "/approve").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("approved")).andExpect(jsonPath("$.decidedAt").exists());
        // extra work during the visit, rejected: the job can still be completed
        propose(j, "{\"kind\":\"extra\",\"title\":\"Новый кабель\",\"amountTenge\":5000}", 201);
        List<JsonNode> all = new ArrayList<>();
        body(mvc.perform(get("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro"))).andReturn()).forEach(all::add);
        UUID extra = UUID.fromString(all.get(1).get("id").asString());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + extra + "/reject").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(jsonPath("$.status").value("rejected"));
        pro(j.pro(), "complete", j.id(), 200);
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/estimates").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(2));
        mvc.perform(get("/api/v1/control/booking-requests/" + j.id() + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='estimate_proposed')]").isNotEmpty())
                .andExpect(jsonPath("$[?(@.action=='estimate_approved')]").isNotEmpty())
                .andExpect(jsonPath("$[?(@.action=='estimate_rejected')]").isNotEmpty());
    }

    @Test void approvedExtraWorkIsAddedToTheFixedPriceAndAnEstimateReplacesIt() throws Exception {
        Job extraOnly = jobAtArrived(20), estimated = jobAtArrived(21); // the listed price is 8000
        for (Object[] c : new Object[][] {{extraOnly, "extra", 13000}, {estimated, "estimate", 5000}}) {
            Job j = (Job) c[0];
            jdbc.sql("UPDATE booking_request SET price_type = 'fixed' WHERE id = :id").param("id", j.id()).update();
            String eid = body(propose(j, "{\"kind\":\"" + c[1] + "\",\"title\":\"Кабель\",\"amountTenge\":5000}", 201)).get("id").asString();
            mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + eid + "/approve")
                    .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
            pro(j.pro(), "start", j.id(), 200);
            pro(j.pro(), "complete", j.id(), 200);
            mvc.perform(get("/api/v1/me/orders/" + j.id()).with(BookingApiTest.as(j.client(), "consumer")))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.card.finalPrice").value(c[2]));
        }
    }

    @Test void anOrderWithoutAFixedPriceIsCompletedOnlyAfterTheCustomerApprovedTheFinalAmount() throws Exception {
        Job j = jobAtArrived(30);
        pro(j.pro(), "start", j.id(), 200);
        String complete = "/api/v1/pro/jobs/" + j.id() + "/complete";
        mvc.perform(post(complete).with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("estimate_required"));
        mvc.perform(post("/api/v1/partner/booking-requests/" + j.id() + "/complete").with(BookingApiTest.as(j.business(), "business"))
                .contentType("application/json").content("{\"reason\":\"Мастер закончил\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("estimate_required"));
        // extra work alone is not a price for an order without a fixed one
        String extra = body(propose(j, "{\"kind\":\"extra\",\"title\":\"Кабель\",\"amountTenge\":5000}", 201)).get("id").asString();
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + extra + "/approve")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post(complete).with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("estimate_required"));
        // a rejected amount can be proposed again
        String rejected = body(propose(j, EST, 201)).get("id").asString();
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + rejected + "/reject")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post(complete).with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("estimate_required"));
        JobFlow.agreePrice(mvc, j.pro(), j.client(), j.id());
        pro(j.pro(), "complete", j.id(), 200);
    }

    @Test void onlyOneOpenProposalAndWithdrawFreesIt() throws Exception {
        Job j = jobAtArrived(11);
        UUID eid = UUID.fromString(body(propose(j, EST, 201)).get("id").asString());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json").content(EST))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("estimate_pending"));
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates/" + eid + "/withdraw").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(jsonPath("$.status").value("withdrawn"));
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates/" + eid + "/withdraw").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + eid + "/approve").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isConflict());            // a withdrawn price cannot be approved
        propose(j, EST, 201);                                 // and a new one is possible
    }

    @Test void decisionIsFinalAndRepeatedApproveIsRejected() throws Exception {
        Job j = jobAtArrived(12);
        UUID eid = UUID.fromString(body(propose(j, EST, 201)).get("id").asString());
        String url = "/api/v1/booking-requests/" + j.id() + "/estimates/" + eid;
        mvc.perform(post(url + "/approve").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post(url + "/approve").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isConflict());
        mvc.perform(post(url + "/reject").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isConflict());
    }

    @Test void validationAndStateRules() throws Exception {
        Job j = jobAtArrived(13);
        propose(j, "{\"kind\":\"estimate\",\"title\":\"x\",\"amountTenge\":0}", 400);
        propose(j, "{\"kind\":\"estimate\",\"title\":\"x\",\"amountTenge\":-5}", 400);
        propose(j, "{\"kind\":\"estimate\",\"title\":\"x\",\"amountTenge\":99999999}", 400);
        propose(j, "{\"kind\":\"gift\",\"title\":\"x\",\"amountTenge\":100}", 400);
        propose(j, "{\"kind\":\"estimate\",\"title\":\"\",\"amountTenge\":100}", 400);
        propose(j, "{\"kind\":\"estimate\",\"title\":\"x\",\"amountTenge\":100,\"lines\":[null]}", 400);
        pro(j.pro(), "start", j.id(), 200);
        JobFlow.agreePrice(mvc, j.pro(), j.client(), j.id());
        pro(j.pro(), "complete", j.id(), 200);
        propose(j, EST, 409);                                 // not after completion
    }

    @Test void aRevisionKeepsTheEarlierPriceAndItsLines() throws Exception {
        Job j = jobAtArrived(21);
        String id = body(propose(j, "{\"kind\":\"estimate\",\"title\":\"first\",\"amountTenge\":2000,\"lines\":"
                + "[{\"kind\":\"service\",\"title\":\"work\",\"qty\":2,\"unitPriceTenge\":1000}]}", 201)).get("id").asString();
        String url = "/api/v1/pro/jobs/" + j.id() + "/estimates/" + id;
        for (int amount : new int[] {3000, 4000}) {
            mvc.perform(put(url).with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                    .content("{\"title\":\"next\",\"amountTenge\":" + amount + "}")).andExpect(status().isOk());
        }
        mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/estimates").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(jsonPath("$[0].amountTenge").value(4000))
                .andExpect(jsonPath("$[0].previousRevisions.length()").value(2))
                .andExpect(jsonPath("$[0].previousRevisions[0].revision").value(1))
                .andExpect(jsonPath("$[0].previousRevisions[0].title").value("first"))
                .andExpect(jsonPath("$[0].previousRevisions[0].amountTenge").value(2000))
                .andExpect(jsonPath("$[0].previousRevisions[0].lines[0].lineTotalTenge").value(2000))
                .andExpect(jsonPath("$[0].previousRevisions[1].amountTenge").value(3000))
                .andExpect(jsonPath("$[0].previousRevisions[1].lines.length()").value(0));
    }

    @Test void theCompanyProposesThePriceOfItsOwnOrder() throws Exception {
        Job j = jobAtArrived(19), other = jobAtArrived(20);
        String url = "/api/v1/partner/booking-requests/" + j.id() + "/estimates";
        mvc.perform(post(url).with(BookingApiTest.as(other.business(), "business")).contentType("application/json").content(EST))
                .andExpect(status().isNotFound());
        mvc.perform(post(url).with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json").content(EST))
                .andExpect(status().isForbidden());
        UUID eid = UUID.fromString(body(mvc.perform(post(url).with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                .content(EST)).andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("proposed")).andReturn()).get("id").asString());
        propose(j, EST, 409);   // one open proposal per order, whoever made it
        // the specialist did not make it, so cannot withdraw it
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates/" + eid + "/withdraw").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isConflict());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + eid + "/approve").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("approved"));
        pro(j.pro(), "start", j.id(), 200);
        pro(j.pro(), "complete", j.id(), 200);
        mvc.perform(post(url).with(BookingApiTest.as(j.business(), "business")).contentType("application/json").content(EST))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(get("/api/v1/control/booking-requests/" + j.id() + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='estimate_proposed' && @.actorRole=='business')]").isNotEmpty());
    }

    @Test void rolesOwnershipAndTenantIsolation() throws Exception {
        Job a = jobAtArrived(16), b = jobAtArrived(17);
        UUID eid = UUID.fromString(body(propose(a, EST, 201)).get("id").asString());
        String est = "/api/v1/booking-requests/" + a.id() + "/estimates/" + eid;
        // another consumer cannot see or decide it
        mvc.perform(get("/api/v1/booking-requests/" + a.id() + "/estimates").with(BookingApiTest.as(b.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(post(est + "/approve").with(BookingApiTest.as(b.client(), "consumer"))).andExpect(status().isNotFound());
        // another specialist cannot propose, list or withdraw
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/estimates").with(BookingApiTest.as(b.pro(), "pro")).contentType("application/json").content(EST)).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/pro/jobs/" + a.id() + "/estimates").with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/estimates/" + eid + "/withdraw").with(BookingApiTest.as(b.pro(), "pro"))).andExpect(status().isNotFound());
        // another tenant cannot read it
        mvc.perform(get("/api/v1/partner/booking-requests/" + a.id() + "/estimates").with(BookingApiTest.as(b.business(), "business"))).andExpect(status().isNotFound());
        // a consumer cannot use the other estimate id with their own booking (id confusion)
        mvc.perform(post("/api/v1/booking-requests/" + b.id() + "/estimates/" + eid + "/approve").with(BookingApiTest.as(b.client(), "consumer"))).andExpect(status().isNotFound());
        // wrong roles
        mvc.perform(post("/api/v1/pro/jobs/" + a.id() + "/estimates").with(BookingApiTest.as(a.client(), "consumer")).contentType("application/json").content(EST)).andExpect(status().isForbidden());
        mvc.perform(post(est + "/approve").with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isForbidden());
        mvc.perform(post(est + "/approve")).andExpect(status().isUnauthorized());
        // still proposed after all the failed attempts
        mvc.perform(get("/api/v1/booking-requests/" + a.id() + "/estimates").with(BookingApiTest.as(a.client(), "consumer")))
                .andExpect(jsonPath("$[0].status").value("proposed"));
    }

    @Test void concurrentProposalsAndDecisionsHaveExactlyOneWinner() throws Exception {
        Job j = jobAtArrived(18);
        ExecutorService pool = Executors.newFixedThreadPool(6);
        try {
            CountDownLatch go = new CountDownLatch(1);
            List<Future<Integer>> f = new ArrayList<>();
            for (int i = 0; i < 6; i++) f.add(pool.submit(() -> {
                go.await();
                return mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json").content(EST))
                        .andReturn().getResponse().getStatus();
            }));
            go.countDown();
            int created = 0, conflict = 0;
            for (Future<Integer> x : f) { int s = x.get(); if (s == 201) created++; else if (s == 409) conflict++; }
            assertThat(created).isEqualTo(1);
            assertThat(conflict).isEqualTo(5);

            JsonNode list = body(mvc.perform(get("/api/v1/booking-requests/" + j.id() + "/estimates").with(BookingApiTest.as(j.client(), "consumer"))).andReturn());
            UUID eid = UUID.fromString(list.get(0).get("id").asString());
            CountDownLatch go2 = new CountDownLatch(1);
            List<Future<Integer>> d = new ArrayList<>();
            for (int i = 0; i < 6; i++) { String act = i % 2 == 0 ? "approve" : "reject"; d.add(pool.submit(() -> {
                go2.await();
                return mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + eid + "/" + act).with(BookingApiTest.as(j.client(), "consumer")))
                        .andReturn().getResponse().getStatus();
            })); }
            go2.countDown();
            int ok = 0;
            for (Future<Integer> x : d) if (x.get() == 200) ok++;
            assertThat(ok).isEqualTo(1);
        } finally { pool.shutdownNow(); }
    }
}
