package com.zangar.homeservices;

import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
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
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Order lifecycle against real PostgreSQL: state machine, roles, tenant isolation, audit trail and concurrency. */
@SpringBootTest
@AutoConfigureMockMvc
class LifecycleApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    private static String uid() { return BookingApiTest.uid(); }

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private UUID createPartnerId(String business) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"P2 " + business + "\",\"memberSubject\":\"" + business + "\"}")).andExpect(status().isCreated()).andReturn();
        return UUID.fromString(body(r).get("id").asString());
    }

    /** Partner + business user + one linked specialist; returns {businessSubject, proSubject, specialistId}. */
    private record Team(String business, String pro, UUID specialist, UUID partner) {}

    private Team team() throws Exception {
        String biz = "biz-" + uid(), pro = "pro-" + uid();
        UUID partner = createPartnerId(biz);
        UUID spec = specialist(partner, pro);
        return new Team(biz, pro, spec, partner);
    }

    private UUID specialist(UUID partner, String proSubject) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists").with(BookingApiTest.control())
                .contentType("application/json").content("{\"name\":\"Мастер " + proSubject + "\",\"memberSubject\":\"" + proSubject + "\"}"))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(body(r).get("id").asString());
    }

    @Test void anOrderOfARestrictedSpecialistIsNotMoved(@Autowired JdbcClient jdbc) throws Exception {
        Team t = team();
        String biz = t.business(), consumer = "c-" + uid();
        UUID service = offer(biz), master = t.specialist();
        specialist(t.partner(), "pro-" + uid()); // another one is free, so only the assignment stands in the way
        String id = body(mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(consumer, "consumer"))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + service + "\",\"slot\":\"" + BookingApiTest.slot(8, 9) + "\",\"street\":\"a\",\"apartment\":\"1\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        String url = "/api/v1/partner/booking-requests/" + id;
        mvc.perform(post(url + "/confirm").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(post(url + "/assign").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"specialistId\":\"" + master + "\"}")).andExpect(status().isOk());
        jdbc.sql("UPDATE specialist SET restricted = true WHERE id = :s").param("s", master).update();
        mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(consumer, "consumer"))
                .contentType("application/json").content("{\"slot\":\"" + BookingApiTest.slot(8, 11) + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("specialist_unavailable"));
    }

    private UUID offer(String business) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(business, "business")).contentType("application/json")
                .content("""
                        {"city":"almaty","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}"""))
                .andExpect(status().isCreated()).andReturn();
        return UUID.fromString(body(r).get("id").asString());
    }

    private String bookingJson(UUID offer, String slot) {
        return """
                {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"Домофон 25"}""".formatted(offer, slot);
    }

    private void book(String consumer, UUID offer, String slot, int expected) throws Exception {
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(consumer, "consumer")).header("Idempotency-Key", "k-" + uid())
                .contentType("application/json").content(bookingJson(offer, slot))).andExpect(status().is(expected));
    }

    private UUID bookingAt(UUID offer, String consumer, int day, int hour) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(consumer, "consumer")).header("Idempotency-Key", "k-" + uid())
                .contentType("application/json").content(bookingJson(offer, BookingApiTest.slot(day, hour)))).andExpect(status().isCreated()).andReturn();
        return UUID.fromString(body(r).get("id").asString());
    }

    private void biz(String sub, String action, UUID id, int expected) throws Exception {
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/" + action).with(BookingApiTest.as(sub, "business")))
                .andExpect(status().is(expected));
    }

    private void assign(String biz, UUID id, UUID spec, int expected) throws Exception {
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/assign").with(BookingApiTest.as(biz, "business"))
                .contentType("application/json").content("{\"specialistId\":\"" + spec + "\"}")).andExpect(status().is(expected));
    }

    private void pro(String sub, String action, UUID id, int expected) throws Exception {
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/" + action).with(BookingApiTest.as(sub, "pro"))).andExpect(status().is(expected));
    }

    private String statusOf(String consumer, UUID id) throws Exception {
        return body(mvc.perform(get("/api/v1/booking-requests/" + id).with(BookingApiTest.as(consumer, "consumer")))
                .andExpect(status().isOk()).andReturn()).get("status").asString();
    }

    // ---- happy path ---------------------------------------------------------------------------------------------

    @Test void fullLifecycleFromRequestToCompletionWithTimelineAndAudit() throws Exception {
        Team t = team();
        UUID offer = offer(t.business());
        String client = "c-" + uid();
        UUID id = bookingAt(offer, client, 4, 10);
        biz(t.business(), "confirm", id, 200);
        assign(t.business(), id, t.specialist(), 200);
        mvc.perform(get("/api/v1/booking-requests/" + id).with(BookingApiTest.as(client, "consumer")))
                .andExpect(jsonPath("$.status").value("assigned")).andExpect(jsonPath("$.specialistName").exists());
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].status").value("assigned"));
        for (String a : List.of("accept", "depart", "arrive", "start")) pro(t.pro(), a, id, 200);
        JobFlow.agreePrice(mvc, t.pro(), client, id);
        pro(t.pro(), "complete", id, 200);
        assertThat(statusOf(client, id)).isEqualTo("completed");

        mvc.perform(get("/api/v1/booking-requests/" + id + "/events").with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(10))
                .andExpect(jsonPath("$[0].action").value("create")).andExpect(jsonPath("$[9].status").value("completed"));
        mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$[1].actorRole").value("business")).andExpect(jsonPath("$[9].actorRole").value("pro"))
                .andExpect(jsonPath("$[9].fromStatus").value("in_progress"));
        // the pro view never carries the consumer
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro"))).andExpect(jsonPath("$[0].consumer").doesNotExist())
                .andExpect(jsonPath("$[0].consumerSubject").doesNotExist());
    }

    // ---- state machine -------------------------------------------------------------------------------------------

    @Test void transitionsOutOfOrderAreRejectedAndTerminalStatesStay() throws Exception {
        Team t = team();
        UUID offer = offer(t.business());
        String client = "c-" + uid();
        UUID id = bookingAt(offer, client, 5, 9);
        assign(t.business(), id, t.specialist(), 409);         // pending cannot be assigned
        biz(t.business(), "confirm", id, 200);
        biz(t.business(), "confirm", id, 409);                  // not pending any more
        biz(t.business(), "decline", id, 409);
        assign(t.business(), id, t.specialist(), 200);
        pro(t.pro(), "start", id, 409);                         // accept first
        pro(t.pro(), "accept", id, 200);
        pro(t.pro(), "accept", id, 409);
        pro(t.pro(), "arrive", id, 409);
        pro(t.pro(), "depart", id, 200);
        mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(client, "consumer")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));  // master is on the way
        pro(t.pro(), "arrive", id, 200);
        pro(t.pro(), "start", id, 200);
        biz(t.business(), "cancel", id, 409);                   // work started: no cancel
        JobFlow.agreePrice(mvc, t.pro(), client, id);
        pro(t.pro(), "complete", id, 200);
        pro(t.pro(), "complete", id, 409);
        assertThat(statusOf(client, id)).isEqualTo("completed");
    }

    @Test void proDeclineReturnsTheJobToTheBusinessAndItCanBeReassigned() throws Exception {
        Team t = team();
        UUID other = specialist(t.partner(), "pro-" + uid());
        UUID offer = offer(t.business());
        String client = "c-" + uid();
        UUID id = bookingAt(offer, client, 6, 9);
        biz(t.business(), "confirm", id, 200);
        assign(t.business(), id, t.specialist(), 200);
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/decline").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("declined"));
        assertThat(statusOf(client, id)).isEqualTo("confirmed");
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro"))).andExpect(jsonPath("$.length()").value(0));
        pro(t.pro(), "accept", id, 404);                        // no longer theirs
        assign(t.business(), id, other, 200);                   // replacement
        mvc.perform(get("/api/v1/partner/booking-requests").param("status", "assigned").with(BookingApiTest.as(t.business(), "business")))
                .andExpect(jsonPath("$[0].specialistId").value(other.toString()));
    }

    @Test void proDeclineWithReasonStoresDetailOnTheEvent() throws Exception {
        Team t = team();
        UUID offer = offer(t.business());
        String client = "c-" + uid();
        UUID id = bookingAt(offer, client, 6, 10);
        biz(t.business(), "confirm", id, 200);
        assign(t.business(), id, t.specialist(), 200);

        // an unknown reason code is refused and the assignment stands
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/decline").with(BookingApiTest.as(t.pro(), "pro"))
                        .contentType("application/json").content("{\"reason\":\"bogus\"}"))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("validation_failed"));
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(t.pro(), "pro")))
                .andExpect(jsonPath("$.length()").value(1));

        mvc.perform(post("/api/v1/pro/jobs/" + id + "/decline").with(BookingApiTest.as(t.pro(), "pro"))
                        .contentType("application/json").content("{\"reason\":\"far\",\"comment\":\"Далеко ехать\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("declined"));
        assertThat(statusOf(client, id)).isEqualTo("confirmed");

        // Control audit carries the same detail as the partner decline (B3 shape)
        var audit = body(mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andReturn());
        boolean audited = false;
        for (var e : audit) if ("decline".equals(e.get("action").asString())) audited = "far: Далеко ехать".equals(e.get("detail").asString());
        assertThat(audited).as("control audit pro decline detail").isTrue();
    }

    @Test void slotStaysOccupiedAfterAssignmentAndIsFreedByCancellation() throws Exception {
        Team t = team();
        UUID offer = offer(t.business());
        UUID id = bookingAt(offer, "c-" + uid(), 7, 11);
        biz(t.business(), "confirm", id, 200);
        assign(t.business(), id, t.specialist(), 200);
        book("c2-" + uid(), offer, BookingApiTest.slot(7, 11), 409);
        biz(t.business(), "cancel", id, 200);
        book("c3-" + uid(), offer, BookingApiTest.slot(7, 11), 201);
    }

    // ---- reschedule -----------------------------------------------------------------------------------------------

    @Test void rescheduleMovesTheSlotAndSendsAnAcceptedJobBackToAssigned() throws Exception {
        Team t = team();
        UUID offer = offer(t.business());
        String client = "c-" + uid();
        UUID id = bookingAt(offer, client, 8, 9);
        UUID busy = bookingAt(offer, "c4-" + uid(), 8, 10);
        mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(client, "consumer"))
                .contentType("application/json").content("{\"slot\":\"" + BookingApiTest.slot(8, 10) + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("slot_taken"));
        mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(client, "consumer"))
                .contentType("application/json").content("{\"slot\":\"" + BookingApiTest.slot(8, 15) + "\"}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_slot"));
        biz(t.business(), "confirm", id, 200);
        assign(t.business(), id, t.specialist(), 200);
        pro(t.pro(), "accept", id, 200);
        mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(client, "consumer"))
                .contentType("application/json").content("{\"slot\":\"" + BookingApiTest.slot(8, 11) + "\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("assigned")).andExpect(jsonPath("$.slot").value(BookingApiTest.slot(8, 11)))
                .andExpect(jsonPath("$.version").value(4));
        // the old slot is free again
        book("c5-" + uid(), offer, BookingApiTest.slot(8, 9), 201);
        assertThat(busy).isNotNull();
    }

    // ---- RBAC and tenancy -----------------------------------------------------------------------------------------------

    @Test void rolesAreSeparatedAndTenantsCannotSeeOrTouchEachOther() throws Exception {
        Team a = team(), b = team();
        UUID offer = offer(a.business());
        String client = "c-" + uid();
        UUID id = bookingAt(offer, client, 9, 9);
        // role separation
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(client, "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(a.business(), "business"))).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/confirm").with(BookingApiTest.as(a.pro(), "pro"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(BookingApiTest.as("x", "control"))).andExpect(status().isForbidden()); // no control audience
        mvc.perform(get("/api/v1/control/booking-requests/" + id + "/events").with(BookingApiTest.as(a.business(), "business"))).andExpect(status().isForbidden());
        // a pro without a linked specialist
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as("pro-unlinked", "pro"))).andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("not_a_specialist"));
        // tenant isolation: partner B sees nothing of A's request, cannot decide, assign, cancel or reschedule it
        biz(b.business(), "confirm", id, 404);
        biz(b.business(), "cancel", id, 404);
        mvc.perform(post("/api/v1/partner/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(b.business(), "business"))
                .contentType("application/json").content("{\"slot\":\"" + BookingApiTest.slot(9, 10) + "\",\"reason\":\"other\"}")).andExpect(status().isNotFound());
        biz(a.business(), "confirm", id, 200);
        assign(b.business(), id, b.specialist(), 404);
        assign(a.business(), id, b.specialist(), 404);          // A cannot use B's specialist either
        assign(a.business(), id, a.specialist(), 200);
        // B's pro cannot act on A's job; another consumer cannot read the timeline
        pro(b.pro(), "accept", id, 404);
        mvc.perform(get("/api/v1/booking-requests/" + id + "/events").with(BookingApiTest.as("intruder", "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/specialists").with(BookingApiTest.as(b.business(), "business")))
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].id").value(b.specialist().toString()));
    }

    @Test void controlCannotLinkOneSubjectTwiceNorCreateForUnknownPartner() throws Exception {
        Team t = team();
        String dup = "pro-" + uid();
        specialist(t.partner(), dup);
        mvc.perform(post("/api/v1/control/partners/" + t.partner() + "/specialists").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"X\",\"memberSubject\":\"" + dup + "\"}")).andExpect(status().isConflict());
        mvc.perform(post("/api/v1/control/partners/" + UUID.randomUUID() + "/specialists").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"X\"}")).andExpect(status().isNotFound());
    }

    // ---- concurrency ------------------------------------------------------------------------------------------------

    private List<Integer> race(int n, Callable<Integer> call) throws Exception {
        ExecutorService pool = Executors.newFixedThreadPool(n);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<Integer>> fs = new ArrayList<>();
        for (int i = 0; i < n; i++) fs.add(pool.submit(() -> { go.await(); return call.call(); }));
        go.countDown();
        List<Integer> out = new ArrayList<>();
        for (var f : fs) out.add(f.get());
        pool.shutdown();
        return out;
    }

    @Test void concurrentDecisionsOnOneRequestHaveExactlyOneWinner() throws Exception {
        Team t = team();
        UUID id = bookingAt(offer(t.business()), "c-" + uid(), 10, 9);
        List<Integer> codes = race(6, () -> mvc.perform(post("/api/v1/partner/booking-requests/" + id + (Math.random() < 0.5 ? "/confirm" : "/decline"))
                .with(BookingApiTest.as(t.business(), "business"))).andReturn().getResponse().getStatus());
        assertThat(codes.stream().filter(c -> c == 200).count()).isEqualTo(1);
        assertThat(codes.stream().filter(c -> c == 409).count()).isEqualTo(5);
    }

    @Test void aSpecialistCannotBeAssignedToTwoJobsAtTheSameTimeEvenUnderRace() throws Exception {
        Team t = team();
        // two offers of the same partner, same start time, one specialist
        UUID o1 = offer(t.business()), o2 = offer(t.business());
        UUID j1 = bookingAt(o1, "c-" + uid(), 11, 10), j2 = bookingAt(o2, "c-" + uid(), 11, 10);
        biz(t.business(), "confirm", j1, 200);
        biz(t.business(), "confirm", j2, 200);
        List<UUID> jobs = List.of(j1, j2);
        // each thread takes its own job; both want the same specialist at the same start time
        ExecutorService pool = Executors.newFixedThreadPool(2);
        CountDownLatch go = new CountDownLatch(1);
        List<Future<Integer>> fs = new ArrayList<>();
        for (UUID j : jobs) fs.add(pool.submit(() -> { go.await();
            return mvc.perform(post("/api/v1/partner/booking-requests/" + j + "/assign").with(BookingApiTest.as(t.business(), "business"))
                    .contentType("application/json").content("{\"specialistId\":\"" + t.specialist() + "\"}")).andReturn().getResponse().getStatus(); }));
        go.countDown();
        List<Integer> res = new ArrayList<>();
        for (var f : fs) res.add(f.get());
        pool.shutdown();
        assertThat(res).containsExactlyInAnyOrder(200, 409);
    }
}
