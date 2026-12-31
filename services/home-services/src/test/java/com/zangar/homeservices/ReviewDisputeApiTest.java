package com.zangar.homeservices;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.JsonNode;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class ReviewDisputeApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    private static final String REVIEW = "{\"rating\":5,\"comment\":\"Быстро и аккуратно\"}";
    private static final String DISPUTE = "{\"reason\":\"quality\",\"description\":\"Розетка не работает\"}";

    private String path(JobFlow.Job j, String tail) { return "/api/v1/booking-requests/" + j.id() + tail; }

    @Test void reviewOnlyAfterCompletionOnceAndVisibleToPartner() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(26);
        mvc.perform(post(path(j, "/review")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(REVIEW))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        f.finish(j);
        mvc.perform(get(path(j, "/review")).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("review_not_found"));
        mvc.perform(post(path(j, "/review")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{\"rating\":6}")).andExpect(status().isBadRequest());
        mvc.perform(post(path(j, "/review")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{\"rating\":0}")).andExpect(status().isBadRequest());
        mvc.perform(post(path(j, "/review")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(REVIEW))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.rating").value(5));
        mvc.perform(post(path(j, "/review")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(REVIEW))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_reviewed"));
        mvc.perform(get(path(j, "/review")).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(jsonPath("$.comment").value("Быстро и аккуратно"));
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/review").with(BookingApiTest.as(j.business(), "business"))).andExpect(jsonPath("$.rating").value(5));
        // isolation
        JobFlow.Job other = f.jobAtArrived(27);
        mvc.perform(get(path(j, "/review")).with(BookingApiTest.as(other.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(post(path(j, "/review")).with(BookingApiTest.as(other.client(), "consumer")).contentType("application/json").content(REVIEW)).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/review").with(BookingApiTest.as(other.business(), "business"))).andExpect(status().isNotFound());
        mvc.perform(post(path(j, "/review")).with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json").content(REVIEW)).andExpect(status().isForbidden());
    }

    @Test void customerConfirmsCompletionOnceAndOnlyAfterCompletion() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(40);
        mvc.perform(post(path(j, "/confirm-completion")).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        f.finish(j);
        mvc.perform(get(path(j, "/completion")).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("completion_not_confirmed"));
        String first = mvc.perform(post(path(j, "/confirm-completion")).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.bookingId").value(j.id().toString())).andReturn().getResponse().getContentAsString();
        // idempotent: the same confirmation time comes back and nothing is duplicated
        mvc.perform(post(path(j, "/confirm-completion")).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.confirmedAt").value(BookingApiTest.JSON.readTree(first).get("confirmedAt").asString()));
        mvc.perform(get(path(j, "/completion")).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        // isolation and roles
        JobFlow.Job other = f.jobAtArrived(41);
        mvc.perform(post(path(j, "/confirm-completion")).with(BookingApiTest.as(other.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get(path(j, "/completion")).with(BookingApiTest.as(other.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(post(path(j, "/confirm-completion")).with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isForbidden());
        mvc.perform(post(path(j, "/confirm-completion")).with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isForbidden());
    }

    @Test void confirmationIsRefusedWhileADisputeIsOpen() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(42);
        f.finish(j);
        mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE)).andExpect(status().isCreated());
        mvc.perform(post(path(j, "/confirm-completion")).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("dispute_open"));
    }

    @Test void disputeLifecycleControlResolvesOnceAndAuditsIt() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(28);
        mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE)).andExpect(status().isConflict());
        f.finish(j);
        mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{\"reason\":\"rude\",\"description\":\"x\"}")).andExpect(status().isBadRequest());
        mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{\"reason\":\"price\",\"description\":\" \"}")).andExpect(status().isBadRequest());
        String body = mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("open")).andReturn().getResponse().getContentAsString();
        String did = BookingApiTest.JSON.readTree(body).get("id").asString();
        mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("dispute_open"));
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/disputes").with(BookingApiTest.as(j.business(), "business"))).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/control/disputes").with(BookingApiTest.control())).andExpect(jsonPath("$[?(@.id=='" + did + "')]").isNotEmpty());
        String res = "{\"outcome\":\"resolved\",\"resolution\":\"Мастер вернётся бесплатно\"}";
        mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(res)).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.as(j.business(), "business")).contentType("application/json").content(res)).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.control()).contentType("application/json").content("{\"outcome\":\"maybe\",\"resolution\":\"x\"}")).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.control()).contentType("application/json").content(res))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("resolved")).andExpect(jsonPath("$.resolution").value("Мастер вернётся бесплатно"));
        org.assertj.core.api.Assertions.assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'dispute.resolved' AND resource_id = :id")
                .param("id", did).query(Long.class).single()).isEqualTo(1);
        mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.control()).contentType("application/json").content(res))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(post("/api/v1/control/disputes/" + java.util.UUID.randomUUID() + "/resolve").with(BookingApiTest.control()).contentType("application/json").content(res)).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/disputes").with(BookingApiTest.control())).andExpect(jsonPath("$[?(@.id=='" + did + "')].status").value(org.hamcrest.Matchers.hasItem("resolved")))
                .andExpect(jsonPath("$[?(@.id=='" + did + "')].orderNumber").value(org.hamcrest.Matchers.hasItem(org.hamcrest.Matchers.startsWith("Z-"))))
                .andExpect(jsonPath("$[?(@.id=='" + did + "')].consumerSubject").doesNotExist());
        mvc.perform(get(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(jsonPath("$[0].status").value("resolved"));
        // a new dispute is possible once the previous one is decided
        mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE)).andExpect(status().isCreated());
        mvc.perform(get("/api/v1/control/booking-requests/" + j.id() + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='dispute_opened')]").isNotEmpty()).andExpect(jsonPath("$[?(@.action=='dispute_resolved')]").isNotEmpty());
        // tenant / consumer isolation
        JobFlow.Job other = f.jobAtArrived(29);
        mvc.perform(get(path(j, "/disputes")).with(BookingApiTest.as(other.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/booking-requests/" + j.id() + "/disputes").with(BookingApiTest.as(other.business(), "business"))).andExpect(status().isNotFound());
    }

    @Test void disputeThreadMessagesReplayAndCancel() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(43);
        f.finish(j);
        String body = mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        String did = BookingApiTest.JSON.readTree(body).get("id").asString();
        String thread = "/disputes/" + did + "/messages";
        // empty at first; the consumer posts, a retry with the same client id replays instead of duplicating
        mvc.perform(get(path(j, thread)).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        java.util.UUID m1 = java.util.UUID.randomUUID();
        String msg = "{\"id\":\"" + m1 + "\",\"body\":\"Розетка греется\"}";
        mvc.perform(post(path(j, thread)).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(msg))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("consumer")).andExpect(jsonPath("$.body").value("Розетка греется"));
        mvc.perform(post(path(j, thread)).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(msg))
                .andExpect(status().isOk());
        mvc.perform(get(path(j, thread)).with(BookingApiTest.as(j.client(), "consumer"))).andExpect(jsonPath("$.length()").value(1));
        // Control answers in the same thread; the partner role may not post here
        mvc.perform(post("/api/v1/control/disputes/" + did + "/messages").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"id\":\"" + java.util.UUID.randomUUID() + "\",\"body\":\"Приняли, рассмотрим за 24 часа\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("control"));
        mvc.perform(post(path(j, thread)).with(BookingApiTest.as(j.business(), "business")).contentType("application/json").content(msg))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/disputes/" + did + "/messages").with(BookingApiTest.control()))
                .andExpect(jsonPath("$.length()").value(2)).andExpect(jsonPath("$[1].authorRole").value("control"));
        // isolation: another consumer sees neither the thread nor a cancel target (404, not 403)
        JobFlow.Job other = f.jobAtArrived(44);
        mvc.perform(get(path(j, thread)).with(BookingApiTest.as(other.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(post(path(j, "/disputes/" + did + "/cancel")).with(BookingApiTest.as(other.client(), "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/disputes/" + java.util.UUID.randomUUID() + "/messages").with(BookingApiTest.control())).andExpect(status().isNotFound());
        // cancel freezes the thread exactly once, and a cancelled dispute frees the booking for a new one
        mvc.perform(post(path(j, "/disputes/" + did + "/cancel")).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("cancelled"));
        mvc.perform(post(path(j, "/disputes/" + did + "/cancel")).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(post(path(j, thread)).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"id\":\"" + java.util.UUID.randomUUID() + "\",\"body\":\"Ещё сообщение\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE))
                .andExpect(status().isCreated());
        mvc.perform(get("/api/v1/control/booking-requests/" + j.id() + "/events").with(BookingApiTest.control()))
                .andExpect(jsonPath("$[?(@.action=='dispute_cancelled')]").isNotEmpty());
    }

    @Test void concurrentResolutionHasOneWinner() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(30);
        f.finish(j);
        String body = mvc.perform(post(path(j, "/disputes")).with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content(DISPUTE))
                .andReturn().getResponse().getContentAsString();
        String did = BookingApiTest.JSON.readTree(body).get("id").asString();
        java.util.concurrent.atomic.AtomicInteger ok = new java.util.concurrent.atomic.AtomicInteger(), conflict = new java.util.concurrent.atomic.AtomicInteger();
        var pool = java.util.concurrent.Executors.newFixedThreadPool(6);
        var futures = new java.util.ArrayList<java.util.concurrent.Future<?>>();
        for (int i = 0; i < 6; i++) futures.add(pool.submit(() -> {
            try {
                int s = mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.control()).contentType("application/json")
                        .content("{\"outcome\":\"rejected\",\"resolution\":\"нет оснований\"}")).andReturn().getResponse().getStatus();
                (s == 200 ? ok : conflict).incrementAndGet();
            } catch (Exception e) { throw new RuntimeException(e); }
        }));
        for (var fu : futures) fu.get();
        pool.shutdown();
        org.assertj.core.api.Assertions.assertThat(ok.get()).isEqualTo(1);
        org.assertj.core.api.Assertions.assertThat(conflict.get()).isEqualTo(5);
    }
}
