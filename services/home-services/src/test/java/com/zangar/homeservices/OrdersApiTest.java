package com.zangar.homeservices;

import com.zangar.homeservices.media.domain.PhotoStorage;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** The customer's order management against real PostgreSQL: list, tabs, search, paging, history, documents, review and isolation. */
@SpringBootTest
@AutoConfigureMockMvc
class OrdersApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final Set<String> STORED = ConcurrentHashMap.newKeySet();

    @TestConfiguration
    static class Fakes {
        @Bean PhotoStorage fakeStorage() {
            return new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
                    return new UploadTarget("https://storage.test/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public UploadTarget viewUrl(String key) {
                    return new UploadTarget("https://storage.test/view/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public void deleteImage(String key) { STORED.remove(key); }
                @Override public boolean exists(String key, long sizeBytes) { return STORED.contains(key); }
            };
        }
    }

    @org.junit.jupiter.api.BeforeEach
    void directoryCity() {
        ensureCity("orders-city");
    }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;
    @Autowired com.zangar.homeservices.booking.application.BookingExpiry bookings;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private String uid() { return BookingApiTest.uid(); }

    private String business() throws Exception {
        String sub = "biz-" + uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"O " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated());
        // Bookable slots need an available specialist (B10 availability).
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(sub, "business")).contentType("application/json")
                .content("{\"name\":\"Мастер " + sub + "\"}")).andExpect(status().isCreated());
        return sub;
    }

    private UUID offer(String biz, String title) throws Exception {
        return UUID.fromString(body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("""
                        {"city":"orders-city","title":"%s","summary":"Описание","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":6000,"masterName":"Алмат",
                         "workStart":"09:00","workEnd":"13:00","slotMinutes":120}""".formatted(title)))
                .andExpect(status().isCreated()).andReturn()).get("id").asString());
    }

    private JsonNode order(String client, UUID offer, int day, int hour) throws Exception {
        return body(mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + uid())
                .contentType("application/json").content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Сатпаева, 24","apartment":"56"}""".formatted(offer, BookingApiTest.slot(day, hour)))
        ).andExpect(status().isCreated()).andReturn());
    }

    /** {@code query} is "?a=b&c=d" with raw (unencoded) values, passed as request parameters. */
    private JsonNode list(String client, String query) throws Exception {
        var req = get("/api/v1/me/orders").with(BookingApiTest.as(client, "consumer"));
        for (String pair : query.substring(1).split("&")) {
            int eq = pair.indexOf('=');
            req = req.param(pair.substring(0, eq), pair.substring(eq + 1));
        }
        return body(mvc.perform(req).andExpect(status().isOk()).andReturn());
    }

    private JsonNode detail(String client, String id) throws Exception {
        return body(mvc.perform(get("/api/v1/me/orders/" + id).with(BookingApiTest.as(client, "consumer"))).andExpect(status().isOk()).andReturn());
    }

    @Test void listIsolatesCustomersFiltersTabsSearchesAndPages() throws Exception {
        String biz = business();
        UUID offer = offer(biz, "Установка смесителя " + uid());
        UUID other = offer(biz, "Замена розетки " + uid());
        String a = "c-" + uid(), b = "c-" + uid();
        JsonNode o1 = order(a, offer, 2, 9), o2 = order(a, other, 3, 9), o3 = order(a, offer, 4, 9);
        order(b, offer, 5, 9);

        // another customer's order never appears; the counts are the customer's own
        JsonNode all = list(a, "?tab=active");
        assertThat(all.get("items").size()).isEqualTo(3);
        assertThat(all.get("counts").get("active").asInt()).isEqualTo(3);
        assertThat(all.get("counts").get("completed").asInt()).isZero();
        assertThat(list(b, "?tab=active").get("items").size()).isEqualTo(1);

        // newest first, and a card carries what the screen needs without extra calls
        JsonNode first = all.get("items").get(0);
        assertThat(first.get("id").asString()).isEqualTo(o3.get("id").asString());
        assertThat(first.get("orderNumber").asString()).startsWith("Z-");
        assertThat(first.get("tab").asString()).isEqualTo("active");
        assertThat(first.get("stages").size()).isEqualTo(4);
        assertThat(first.get("stages").get(0).get("code").asString()).isEqualTo("accepted");
        assertThat(first.get("stages").get(0).get("state").asString()).isEqualTo("done");
        assertThat(first.get("stages").get(1).get("code").asString()).isEqualTo("master_waiting");
        assertThat(first.get("stages").get(1).get("state").asString()).isEqualTo("current");
        assertThat(first.get("stages").get(2).get("state").asString()).isEqualTo("upcoming");
        assertThat(first.get("slotEnd").asString()).isNotEqualTo(first.get("slot").asString());

        // search by order number and by service title, case-insensitive; wildcards are not special
        String number = o2.get("orderNumber").asString();
        JsonNode byNumber = list(a, "?tab=active&q=" + number.toLowerCase());
        assertThat(byNumber.get("items").size()).isEqualTo(1);
        assertThat(byNumber.get("items").get(0).get("id").asString()).isEqualTo(o2.get("id").asString());
        assertThat(list(a, "?tab=active&q=РОЗЕТКИ").get("total").asInt()).isEqualTo(1);
        assertThat(list(a, "?tab=active&q=%").get("items").size()).isZero();
        assertThat(list(a, "?tab=active&q=_").get("items").size()).isZero();

        // paging by cursor: no duplicates, no gaps, the last page has no cursor
        JsonNode p1 = list(a, "?tab=active&limit=2");
        assertThat(p1.get("items").size()).isEqualTo(2);
        assertThat(p1.get("total").asInt()).isEqualTo(3);
        String cursor = p1.get("nextCursor").asString();
        JsonNode p2 = list(a, "?tab=active&limit=2&cursor=" + cursor);
        assertThat(p2.get("items").size()).isEqualTo(1);
        assertThat(p2.get("nextCursor").isNull()).isTrue();
        List<String> ids = new ArrayList<>();
        p1.get("items").forEach(i -> ids.add(i.get("id").asString()));
        p2.get("items").forEach(i -> ids.add(i.get("id").asString()));
        assertThat(ids).containsExactly(o3.get("id").asString(), o2.get("id").asString(), o1.get("id").asString());

        // invalid input is a 400, never a 500
        mvc.perform(get("/api/v1/me/orders?tab=nope").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/orders?limit=0").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/orders?limit=51").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/orders?cursor=garbage").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isBadRequest());
        // only a customer token may use it
        mvc.perform(get("/api/v1/me/orders").with(BookingApiTest.as("x", "business"))).andExpect(status().isForbidden());
    }

    @Test void cancelWithReasonMovesToCancelledTabAndOnlyTheOwnerSeesTheReason() throws Exception {
        String biz = business();
        UUID offer = offer(biz, "Уборка " + uid());
        String a = "c-" + uid(), b = "c-" + uid();
        JsonNode o = order(a, offer, 2, 9);
        String id = o.get("id").asString();
        // another customer cannot cancel or read it
        mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(b, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/orders/" + id).with(BookingApiTest.as(b, "consumer"))).andExpect(status().isNotFound());
        // too long a reason is refused before anything changes
        mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"reason\":\"" + "x".repeat(301) + "\"}")).andExpect(status().isBadRequest());
        assertThat(detail(a, id).get("card").get("status").asString()).isEqualTo("pending");
        mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"reason\":\"Передумал\"}")).andExpect(status().isOk()).andExpect(jsonPath("$.status").value("cancelled"));
        // a second cancel is refused, the reason stays
        mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isConflict());
        JsonNode cancelled = list(a, "?tab=cancelled");
        assertThat(cancelled.get("items").size()).isEqualTo(1);
        JsonNode card = cancelled.get("items").get(0);
        assertThat(card.get("cancelReason").asString()).isEqualTo("Передумал");
        assertThat(card.get("cancelledAt").isNull()).isFalse();
        assertThat(card.get("stages").size()).isZero();
        assertThat(list(a, "?tab=active").get("items").size()).isZero();
        assertThat(list(a, "?tab=active").get("counts").get("cancelled").asInt()).isEqualTo(1);
        // the action list of a cancelled order is empty, and the history shows the cancel event with the reason
        JsonNode d = detail(a, id);
        assertThat(d.get("actions").get("cancel").asBoolean()).isFalse();
        assertThat(d.get("actions").get("reschedule").asBoolean()).isFalse();
        JsonNode last = d.get("events").get(d.get("events").size() - 1);
        assertThat(last.get("code").asString()).isEqualTo("cancel");
        assertThat(last.get("detail").asString()).isEqualTo("Передумал");
        // no reason: a cancel without a body is still valid (older clients)
        JsonNode o2 = order(a, offer, 3, 9);
        mvc.perform(post("/api/v1/booking-requests/" + o2.get("id").asString() + "/cancel").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isOk());
        assertThat(detail(a, o2.get("id").asString()).get("card").get("cancelReason").isNull()).isTrue();
    }

    @Test void historyIsBuiltFromRealEventsAndActionsFollowTheStatus() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(21);
        String id = j.id().toString();
        JsonNode d = detail(j.client(), id);
        assertThat(d.get("card").get("status").asString()).isEqualTo("arrived");
        List<String> codes = new ArrayList<>();
        d.get("events").forEach(e -> codes.add(e.get("code").asString()));
        assertThat(codes).containsExactly("create", "confirm", "assign", "accept", "depart", "arrive");
        // the master is the one the partner assigned; the surname is abbreviated and no account identifier leaks
        assertThat(d.get("master").get("name").asString()).endsWith(".");
        assertThat(d.toString()).doesNotContain(j.pro()).doesNotContain(j.business());
        // the assign event names the master as the server knew them at that moment
        JsonNode assign = d.get("events").get(2);
        assertThat(assign.get("detail").asString()).endsWith(".");
        // stage line: master step is current (arrived), work not started
        assertThat(d.get("card").get("stages").get(1).get("code").asString()).isEqualTo("master_arrived");
        assertThat(d.get("card").get("stages").get(2).get("state").asString()).isEqualTo("upcoming");
        // arrived: cannot cancel any more (existing rule), contact possible, no review/confirm yet
        JsonNode actions = d.get("actions");
        assertThat(actions.get("cancel").asBoolean()).isFalse();
        assertThat(actions.get("reschedule").asBoolean()).isFalse();
        assertThat(actions.get("contact").asBoolean()).isTrue();
        assertThat(actions.get("review").asBoolean()).isFalse();
        assertThat(actions.get("confirmCompletion").asBoolean()).isFalse();
        // the same rules guard the endpoints: a direct call is refused
        mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isConflict());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/confirm-completion").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isConflict());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"rating\":5}")).andExpect(status().isConflict());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/disputes").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"reason\":\"quality\",\"description\":\"x\"}")).andExpect(status().isConflict());
        // before the work there are no documents
        mvc.perform(get("/api/v1/me/orders/" + id + "/documents/estimate").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("document_not_issued"));

        // the master proposes an estimate on site; the customer approves it; it becomes the actual cost
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/start").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}")).andExpect(status().isCreated());
        assertThat(detail(j.client(), id).get("actions").get("estimatePending").asBoolean()).isTrue();
        JsonNode docs = body(mvc.perform(get("/api/v1/me/orders/" + id + "/documents").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        assertThat(docs.get(0).get("type").asString()).isEqualTo("estimate");
        assertThat(docs.get(0).get("state").asString()).isEqualTo("available");
        // no completion act is generated, so none is claimed
        assertThat(docs.get(1).get("type").asString()).isEqualTo("completion_act");
        assertThat(docs.get(1).get("state").asString()).isEqualTo("not_issued");
        JsonNode est = body(mvc.perform(get("/api/v1/me/orders/" + id + "/documents/estimate").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        String estimateId = est.get("lines").get(0).get("id").asString();
        assertThat(est.get("approvedTotal").asInt()).isZero();
        mvc.perform(post("/api/v1/booking-requests/" + id + "/estimates/" + estimateId + "/approve").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/complete").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());

        JsonNode done = detail(j.client(), id);
        assertThat(done.get("card").get("tab").asString()).isEqualTo("completed");
        assertThat(done.get("card").get("finalPrice").asInt()).isEqualTo(15000);
        assertThat(done.get("card").get("completedAt").isNull()).isFalse();
        assertThat(done.get("card").get("stages").get(3).get("state").asString()).isEqualTo("done");
        assertThat(done.get("actions").get("review").asBoolean()).isTrue();
        assertThat(done.get("actions").get("confirmCompletion").asBoolean()).isTrue();
        assertThat(done.get("actions").get("dispute").asBoolean()).isTrue();
        assertThat(done.get("actions").get("contact").asBoolean()).isFalse();
        JsonNode completed = list(j.client(), "?tab=completed");
        assertThat(completed.get("items").size()).isEqualTo(1);
        assertThat(completed.get("items").get(0).get("finalPrice").asInt()).isEqualTo(15000);
        assertThat(completed.get("items").get(0).get("review").isNull()).isTrue();
        // confirming completion removes the confirm action and is idempotent
        mvc.perform(post("/api/v1/booking-requests/" + id + "/confirm-completion").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/confirm-completion").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        JsonNode confirmed = detail(j.client(), id);
        assertThat(confirmed.get("actions").get("confirmCompletion").asBoolean()).isFalse();
        assertThat(confirmed.get("completionConfirmedAt").isNull()).isFalse();
        // another customer sees none of it
        String stranger = "c-" + uid();
        mvc.perform(get("/api/v1/me/orders/" + id + "/documents").with(BookingApiTest.as(stranger, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/orders/" + id + "/documents/estimate").with(BookingApiTest.as(stranger, "consumer"))).andExpect(status().isNotFound());
        assertThat(list(stranger, "?tab=completed").get("items").size()).isZero();
    }

    /**
     * One order across all four surfaces the apps actually call, in order:
     * consumer creates, business confirms/assigns and reads its partner views,
     * pro works (start, estimate, photo, complete), consumer approves the
     * estimate, confirms completion and reviews; business then reads the
     * final partner state (estimates, photos, events, review, disputes).
     */
    @Test void oneOrderJourneyAcrossConsumerBusinessAndProSurfaces() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(33);
        String id = j.id().toString();

        // business sees the whole pre-arrival trail with actor roles
        JsonNode events = body(mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/events")
                .with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isOk()).andReturn());
        List<String> actions = new ArrayList<>();
        events.forEach(e -> actions.add(e.get("action").asString()));
        assertThat(actions).containsExactly("create", "confirm", "assign", "accept", "depart", "arrive");
        assertThat(events.get(0).get("actorRole").asString()).isEqualTo("consumer");
        assertThat(events.get(1).get("actorRole").asString()).isEqualTo("business");
        assertThat(events.get(3).get("actorRole").asString()).isEqualTo("pro");

        // pro starts and proposes the estimate; business reads it as proposed
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/start").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}"))
                .andExpect(status().isCreated());
        JsonNode proposed = body(mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/estimates")
                .with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isOk()).andReturn());
        assertThat(proposed.size()).isEqualTo(1);
        assertThat(proposed.get(0).get("status").asString()).isEqualTo("proposed");
        assertThat(proposed.get(0).get("amountTenge").asInt()).isEqualTo(15000);

        // consumer approves; the partner view flips to approved with a decision time
        JsonNode est = body(mvc.perform(get("/api/v1/me/orders/" + id + "/documents/estimate")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        String estimateId = est.get("lines").get(0).get("id").asString();
        mvc.perform(post("/api/v1/booking-requests/" + id + "/estimates/" + estimateId + "/approve")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        JsonNode approved = body(mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/estimates")
                .with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isOk()).andReturn());
        assertThat(approved.get(0).get("status").asString()).isEqualTo("approved");
        assertThat(approved.get(0).get("decidedAt").isNull()).isFalse();

        // pro uploads the after photo; business lists and opens it
        JsonNode up = body(mvc.perform(post("/api/v1/pro/jobs/" + id + "/photos").with(BookingApiTest.as(j.pro(), "pro"))
                        .contentType("application/json").content("{\"kind\":\"after\",\"contentType\":\"image/jpeg\",\"sizeBytes\":2048}"))
                .andExpect(status().isCreated()).andReturn());
        String pid = up.get("photo").get("id").asString();
        STORED.add("bookings/" + id + "/" + pid);
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.pro(), "pro")))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/photos").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].kind").value("after"));
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/photos/" + pid + "/view")
                        .with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.url").value("https://storage.test/view/bookings/" + id + "/" + pid));

        // pro completes; consumer confirms completion and reviews
        mvc.perform(post("/api/v1/pro/jobs/" + id + "/complete").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        JsonNode doneEvents = body(mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/events")
                .with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isOk()).andReturn());
        assertThat(doneEvents.get(doneEvents.size() - 1).get("toStatus").asString()).isEqualTo("completed");
        mvc.perform(post("/api/v1/booking-requests/" + id + "/confirm-completion")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(j.client(), "consumer"))
                        .contentType("application/json").content("{\"rating\":5,\"comment\":\"Отлично\"}"))
                .andExpect(status().is2xxSuccessful());

        // business closes the loop: review visible, no disputes on a clean job
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/review").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.rating").value(5)).andExpect(jsonPath("$.comment").value("Отлично"));
        mvc.perform(get("/api/v1/partner/booking-requests/" + id + "/disputes").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        assertThat(detail(j.client(), id).get("card").get("tab").asString()).isEqualTo("completed");
    }

    @Test void rescheduleIsRecordedAndGatedByStatus() throws Exception {
        String biz = business();
        UUID offer = offer(biz, "Ремонт " + uid());
        String a = "c-" + uid();
        JsonNode o = order(a, offer, 2, 9);
        String id = o.get("id").asString();
        JsonNode before = detail(a, id);
        assertThat(before.get("actions").get("reschedule").asBoolean()).isTrue();
        assertThat(before.get("actions").get("cancel").asBoolean()).isTrue();
        assertThat(before.get("actions").get("contact").asBoolean()).isFalse(); // no master yet
        String newSlot = BookingApiTest.slot(3, 11);
        mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"slot\":\"" + newSlot + "\"}")).andExpect(status().isOk());
        JsonNode after = detail(a, id);
        JsonNode last = after.get("events").get(after.get("events").size() - 1);
        assertThat(last.get("code").asString()).isEqualTo("reschedule");
        assertThat(java.time.OffsetDateTime.parse(last.get("detail").asString()).toInstant()).isEqualTo(java.time.OffsetDateTime.parse(newSlot).toInstant());
        // a slot the service does not offer is refused
        mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"slot\":\"" + BookingApiTest.slot(3, 23) + "\"}")).andExpect(status().isUnprocessableEntity());
        // after cancelling, rescheduling is refused even by a direct call
        mvc.perform(post("/api/v1/booking-requests/" + id + "/cancel").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/reschedule").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"slot\":\"" + BookingApiTest.slot(4, 9) + "\"}")).andExpect(status().isConflict());
    }

    // ---- reviews -------------------------------------------------------------------------------------------------------

    private UUID reviewPhoto(String owner) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/me/review-photos").with(BookingApiTest.as(owner, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isCreated()).andReturn();
        UUID id = UUID.fromString(body(r).get("photo").get("id").asString());
        assertThat(body(r).get("uploadUrl").asString()).isEqualTo("https://storage.test/review-photos/" + id);
        // not stored yet: confirming is refused, nothing is claimed
        mvc.perform(post("/api/v1/me/review-photos/" + id + "/confirm").with(BookingApiTest.as(owner, "consumer"))).andExpect(status().isConflict());
        STORED.add("review-photos/" + id);
        mvc.perform(post("/api/v1/me/review-photos/" + id + "/confirm").with(BookingApiTest.as(owner, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("uploaded"));
        return id;
    }

    @Test void reviewStoresCriteriaAndPhotosOncePerOrderAndRatesTheMasterOnlyWhenPublished() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(22);
        String id = j.id().toString();
        UUID photo = reviewPhoto(j.client());          // a photo can be prepared even before the order is finished
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"rating\":5}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        f.finish(j);
        assertThat(detail(j.client(), id).get("master").get("reviewCount").asInt()).isZero();

        // validation on the server: rating range, comment length, too many photos
        String as = j.client();
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(as, "consumer")).contentType("application/json")
                .content("{\"rating\":0}")).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(as, "consumer")).contentType("application/json")
                .content("{\"rating\":4,\"comment\":\"" + "я".repeat(501) + "\"}")).andExpect(status().isBadRequest());
        List<UUID> six = new ArrayList<>();
        for (int i = 0; i < 6; i++) six.add(UUID.randomUUID());
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(as, "consumer")).contentType("application/json")
                .content("{\"rating\":4,\"photoIds\":" + BookingApiTest.JSON.writeValueAsString(six) + "}")).andExpect(status().isBadRequest());
        // someone else's photo, a missing photo and a duplicate listing are all refused and nothing is kept
        UUID foreign = reviewPhoto("c-" + uid());
        for (String bad : List.of("[\"" + foreign + "\"]", "[\"" + UUID.randomUUID() + "\"]", "[\"" + photo + "\",\"" + photo + "\"]")) {
            mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(as, "consumer")).contentType("application/json")
                    .content("{\"rating\":4,\"photoIds\":" + bad + "}")).andExpect(status().isUnprocessableEntity());
        }
        mvc.perform(get("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(as, "consumer"))).andExpect(status().isNotFound());

        // the review: criteria independent, defaults not selected, photos attached
        UUID photo2 = reviewPhoto(as);
        MvcResult created = mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(as, "consumer")).contentType("application/json")
                .content("{\"rating\":5,\"comment\":\"Качественно и быстро\",\"punctual\":true,\"tidy\":true,\"photoIds\":[\"" + photo + "\",\"" + photo2 + "\"]}"))
                .andExpect(status().isCreated()).andReturn();
        JsonNode review = body(created);
        assertThat(review.get("criteria").get("punctual").asBoolean()).isTrue();
        assertThat(review.get("criteria").get("quality").asBoolean()).isFalse();
        assertThat(review.get("criteria").get("tidy").asBoolean()).isTrue();
        assertThat(review.get("published").asBoolean()).isFalse();
        assertThat(review.get("photos").size()).isEqualTo(2);
        // one review per order; a repeat is refused and changes nothing
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(as, "consumer")).contentType("application/json")
                .content("{\"rating\":1}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_reviewed"));
        // the attached photos are no longer deletable and cannot be reused by another review
        mvc.perform(delete("/api/v1/me/review-photos/" + photo).with(BookingApiTest.as(as, "consumer"))).andExpect(status().isConflict());
        // the photo is readable by the owner of the order only
        mvc.perform(get("/api/v1/booking-requests/" + id + "/review/photos/" + photo + "/view").with(BookingApiTest.as(as, "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.url").value("https://storage.test/view/review-photos/" + photo));
        mvc.perform(get("/api/v1/booking-requests/" + id + "/review/photos/" + photo + "/view").with(BookingApiTest.as("c-" + uid(), "consumer")))
                .andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/booking-requests/" + id + "/review/photos/" + foreign + "/view").with(BookingApiTest.as(as, "consumer")))
                .andExpect(status().isNotFound());
        String controlReview = "/api/v1/control/reviews/" + review.get("id").asString();
        mvc.perform(get(controlReview).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.photos.length()").value(2))
                .andExpect(jsonPath("$.photos[0].storageKey").doesNotExist());
        String view = controlReview + "/photos/" + photo + "/view";
        mvc.perform(get(view).with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.url").value("https://storage.test/view/review-photos/" + photo));
        mvc.perform(get(view).with(BookingApiTest.as(as, "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(controlReview + "/photos/" + foreign + "/view").with(BookingApiTest.control()))
                .andExpect(status().isNotFound());
        // the order detail and the card show the review
        JsonNode d = detail(as, id);
        assertThat(d.get("review").get("rating").asInt()).isEqualTo(5);
        assertThat(d.get("review").get("photos").size()).isEqualTo(2);
        assertThat(d.get("actions").get("review").asBoolean()).isFalse();
        assertThat(list(as, "?tab=completed").get("items").get(0).get("review").get("rating").asInt()).isEqualTo(5);

        String performance = "/api/v1/control/performance";
        String specialist = jdbc.sql("SELECT specialist_id::text FROM booking_request WHERE id = :id")
                .param("id", j.id()).query(String.class).single();
        String partner = jdbc.sql("SELECT partner_id::text FROM booking_request WHERE id = :id")
                .param("id", j.id()).query(String.class).single();
        mvc.perform(get(performance).param("partnerId", partner)).andExpect(status().isUnauthorized());
        for (String role : List.of("consumer", "business", "pro")) {
            mvc.perform(get(performance).param("partnerId", partner).with(BookingApiTest.as(as, role))).andExpect(status().isForbidden());
        }
        mvc.perform(get(performance).with(BookingApiTest.control())).andExpect(status().is(422));
        mvc.perform(get(performance).param("partnerId", partner).param("specialistId", specialist)
                .with(BookingApiTest.control())).andExpect(status().is(422));
        mvc.perform(get(performance).param("specialistId", UUID.randomUUID().toString())
                .with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(get(performance).param("specialistId", specialist).with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.completed").value(1))
                .andExpect(jsonPath("$.reviews").value(0)).andExpect(jsonPath("$.rating").doesNotExist());
        // the rating follows the existing rule: only a review published by Control counts
        assertThat(d.get("master").get("reviewCount").asInt()).isZero();
        mvc.perform(put("/api/v1/control/reviews/" + review.get("id").asString() + "/publication").with(BookingApiTest.control())
                .contentType("application/json").content("{\"published\":true}")).andExpect(status().isNoContent());
        for (String filter : List.of("specialistId=" + specialist, "partnerId=" + partner)) {
            mvc.perform(get(performance + "?" + filter).with(BookingApiTest.control()))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.reviews").value(1))
                    .andExpect(jsonPath("$.months.length()").value(6)).andExpect(jsonPath("$.stars.length()").value(5))
                    .andExpect(jsonPath("$.punctual").value(1)).andExpect(jsonPath("$.quality").value(0))
                    .andExpect(jsonPath("$.tidy").value(1)).andExpect(jsonPath("$.completed30").value(1))
                    .andExpect(jsonPath("$.stars[" + (review.get("rating").asInt() - 1) + "]").value(1));
        }
        JsonNode rated = detail(as, id);
        assertThat(rated.get("master").get("reviewCount").asInt()).isEqualTo(1);
        assertThat(rated.get("master").get("rating").asDouble()).isEqualTo(5.0);
        assertThat(rated.get("review").get("published").asBoolean()).isTrue();
    }

    @Test void controlReviewsListFiltersByPublication() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(41);
        f.finish(j);
        String id = j.id().toString();
        JsonNode review = body(mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"rating\":4,\"comment\":\"Хорошо\",\"punctual\":true}")).andExpect(status().isCreated()).andReturn());
        String rid = review.get("id").asString();
        // a consumer token never reaches the moderation queue
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
        // unpublished by default: visible in the pending queue with moderation context, no consumer identity
        JsonNode pending = body(mvc.perform(get("/api/v1/control/reviews?published=false").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        JsonNode found = null;
        for (JsonNode r : pending) {
            if (r.get("id").asString().equals(rid)) found = r;
        }
        assertThat(found).isNotNull();
        assertThat(found.get("bookingId").asString()).isEqualTo(id);
        assertThat(found.get("published").asBoolean()).isFalse();
        assertThat(found.get("rating").asInt()).isEqualTo(4);
        assertThat(found.get("comment").asText()).isEqualTo("Хорошо");
        assertThat(found.get("punctual").asBoolean()).isTrue();
        assertThat(found.get("quality").asBoolean()).isFalse();
        assertThat(found.get("orderNumber").asText()).startsWith("Z-");
        assertThat(found.get("serviceTitle").asText()).isNotBlank();
        assertThat(found.get("partnerName").asText()).isNotBlank();
        assertThat(found.has("consumerSubject")).isFalse();
        String queue = "/api/v1/control/reviews";
        mvc.perform(get(queue + "/" + rid).with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isForbidden());
        mvc.perform(put(queue + "/" + rid + "/publication").with(BookingApiTest.as(j.client(), "consumer"))
                .contentType("application/json").content("{\"published\":true}"))
                .andExpect(status().isForbidden());
        String number = found.get("orderNumber").asText();
        mvc.perform(get(queue).param("q", number).param("rating", "4").param("limit", "1").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].id").value(rid));
        mvc.perform(get(queue).param("q", number).param("offset", "1").with(BookingApiTest.control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$").isEmpty());
        mvc.perform(get(queue).param("rating", "6").with(BookingApiTest.control())).andExpect(status().isBadRequest());
        mvc.perform(get(queue + "/summary").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
        JsonNode summary = body(mvc.perform(get(queue + "/summary").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(summary.get("positive").asLong()).isPositive();
        assertThat(summary.get("total").asLong()).isEqualTo(summary.get("positive").asLong()
                + summary.get("neutral").asLong() + summary.get("negative").asLong());
        // after publication it leaves the pending queue and enters the published list
        mvc.perform(put("/api/v1/control/reviews/" + rid + "/publication").with(BookingApiTest.control())
                .contentType("application/json").content("{\"published\":true}")).andExpect(status().isNoContent());
        JsonNode stillPending = body(mvc.perform(get("/api/v1/control/reviews?published=false").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        boolean leaked = false;
        for (JsonNode r : stillPending) {
            if (r.get("id").asString().equals(rid)) leaked = true;
        }
        assertThat(leaked).isFalse();
        JsonNode publishedList = body(mvc.perform(get("/api/v1/control/reviews?published=true").with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        boolean listed = false;
        for (JsonNode r : publishedList) {
            if (r.get("id").asString().equals(rid)) listed = true;
        }
        assertThat(listed).isTrue();
    }

    @Test void reviewIsRefusedOnAnotherCustomersAndOnACancelledOrderAndConcurrentSubmitsCreateOne() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(23);
        f.finish(j);
        String id = j.id().toString();
        mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as("c-" + uid(), "consumer")).contentType("application/json")
                .content("{\"rating\":5}")).andExpect(status().isNotFound());
        // concurrent submissions: exactly one wins
        var pool = java.util.concurrent.Executors.newFixedThreadPool(4);
        List<java.util.concurrent.Future<Integer>> results = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            results.add(pool.submit(() -> mvc.perform(post("/api/v1/booking-requests/" + id + "/review").with(BookingApiTest.as(j.client(), "consumer"))
                    .contentType("application/json").content("{\"rating\":4}")).andReturn().getResponse().getStatus()));
        }
        int created = 0, conflict = 0;
        for (var r : results) {
            int s = r.get();
            if (s == 201) created++;
            else if (s == 409) conflict++;
        }
        pool.shutdown();
        assertThat(created).isEqualTo(1);
        assertThat(conflict).isEqualTo(3);

        // a cancelled order cannot be reviewed
        String biz = business();
        UUID offer = offer(biz, "Отмена " + uid());
        String a = "c-" + uid();
        JsonNode o = order(a, offer, 2, 9);
        mvc.perform(post("/api/v1/booking-requests/" + o.get("id").asString() + "/cancel").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + o.get("id").asString() + "/review").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"rating\":5}")).andExpect(status().isConflict());
    }

    @Test void reviewPhotoLimitDeleteAndOwnership() throws Exception {
        String a = "c-" + uid();
        List<UUID> ids = new ArrayList<>();
        for (int i = 0; i < 5; i++) ids.add(reviewPhoto(a));
        mvc.perform(post("/api/v1/me/review-photos").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/png\",\"sizeBytes\":10}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("photo_limit"));
        // bad type / size are refused before any reservation
        mvc.perform(post("/api/v1/me/review-photos").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/gif\",\"sizeBytes\":10}")).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/me/review-photos").with(BookingApiTest.as(a, "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/png\",\"sizeBytes\":10485761}")).andExpect(status().isBadRequest());
        // someone else cannot confirm, view or delete it (404 / no-op)
        String b = "c-" + uid();
        mvc.perform(post("/api/v1/me/review-photos/" + ids.get(0) + "/confirm").with(BookingApiTest.as(b, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/review-photos/" + ids.get(0) + "/view").with(BookingApiTest.as(b, "consumer"))).andExpect(status().isNotFound());
        mvc.perform(delete("/api/v1/me/review-photos/" + ids.get(0)).with(BookingApiTest.as(b, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/review-photos/" + ids.get(0) + "/view").with(BookingApiTest.as(a, "consumer"))).andExpect(status().isOk());
        // the owner deletes one (row and object) and may add another
        mvc.perform(delete("/api/v1/me/review-photos/" + ids.get(0)).with(BookingApiTest.as(a, "consumer"))).andExpect(status().isNoContent());
        assertThat(STORED).doesNotContain("review-photos/" + ids.get(0));
        mvc.perform(delete("/api/v1/me/review-photos/" + ids.get(0)).with(BookingApiTest.as(a, "consumer"))).andExpect(status().isNoContent()); // idempotent
        reviewPhoto(a);
        // business and pro tokens have no access
        mvc.perform(post("/api/v1/me/review-photos").with(BookingApiTest.as(a, "business")).contentType("application/json")
                .content("{\"contentType\":\"image/png\",\"sizeBytes\":10}")).andExpect(status().isForbidden());
    }

    @Test void declinedAndPartnerCancelledOrdersAreInTheCancelledTabWithoutTheirReason() throws Exception {
        String biz = business();
        UUID offer = offer(biz, "Отказ " + uid());
        String a = "c-" + uid();
        JsonNode o = order(a, offer, 2, 9);
        mvc.perform(post("/api/v1/partner/booking-requests/" + o.get("id").asString() + "/decline").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        JsonNode card = list(a, "?tab=cancelled").get("items").get(0);
        assertThat(card.get("status").asString()).isEqualTo("declined");
        assertThat(card.get("cancelReason").isNull()).isTrue();
        assertThat(card.get("cancelledAt").isNull()).isFalse();
        JsonNode o2 = order(a, offer, 3, 9);
        mvc.perform(post("/api/v1/partner/booking-requests/" + o2.get("id").asString() + "/confirm").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/booking-requests/" + o2.get("id").asString() + "/cancel").with(BookingApiTest.as(biz, "business"))).andExpect(status().isOk());
        JsonNode d = detail(a, o2.get("id").asString());
        assertThat(d.get("card").get("status").asString()).isEqualTo("cancelled");
        assertThat(d.get("card").get("cancelReason").isNull()).isTrue();
        assertThat(list(a, "?tab=cancelled").get("total").asInt()).isEqualTo(2);
    }

    @Test void disputeThreadPhotoReserveConfirmAttachAndView() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(45);
        f.finish(j);
        String id = j.id().toString();
        String dbody = mvc.perform(post("/api/v1/booking-requests/" + id + "/disputes").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"reason\":\"quality\",\"description\":\"Течёт после ремонта\"}")).andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String did = body(mvc.perform(get("/api/v1/booking-requests/" + id + "/disputes").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn()).get(0).get("id").asString();
        assertThat(did).isNotBlank();
        String base = "/api/v1/booking-requests/" + id + "/disputes/" + did;
        var r = mvc.perform(post(base + "/photos").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String pid = body(mvc.perform(post(base + "/photos").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/png\",\"sizeBytes\":10}")).andExpect(status().isCreated()).andReturn()).get("photo").get("id").asString();
        assertThat(BookingApiTest.JSON.readTree(r).get("uploadUrl").asString()).isEqualTo("https://storage.test/dispute-photos/" + did + "/" + BookingApiTest.JSON.readTree(r).get("photo").get("id").asString());
        mvc.perform(post(base + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isConflict());
        STORED.add("dispute-photos/" + did + "/" + pid);
        mvc.perform(post(base + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("uploaded"));
        // a message with an unknown photo is refused whole; with the reserved one it attaches
        mvc.perform(post(base + "/messages").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Фото течи\",\"photoIds\":[\"" + UUID.randomUUID() + "\"]}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_photos"));
        mvc.perform(post(base + "/messages").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Фото течи\",\"photoIds\":[\"" + pid + "\"]}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.photos.length()").value(1)).andExpect(jsonPath("$.photos[0].id").value(pid));
        mvc.perform(get(base + "/photos/" + pid + "/view").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.url").value("https://storage.test/view/dispute-photos/" + did + "/" + pid));
        mvc.perform(get("/api/v1/control/disputes/" + did + "/photos/" + pid + "/view").with(BookingApiTest.control())).andExpect(status().isOk());
        // reserving against a decided dispute is refused
        mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"outcome\":\"resolved\",\"resolution\":\"Мастер устранит\"}")).andExpect(status().isOk());
        mvc.perform(post(base + "/photos").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isConflict());
    }

    @Test void partnerDisputeThreadPostReadScopeAndPhotos() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(46);
        f.finish(j);
        String id = j.id().toString();
        mvc.perform(post("/api/v1/booking-requests/" + id + "/disputes").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"reason\":\"quality\",\"description\":\"После ремонта снова течёт\"}")).andExpect(status().isCreated());
        String did = body(mvc.perform(get("/api/v1/booking-requests/" + id + "/disputes").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn()).get(0).get("id").asString();
        String base = "/api/v1/partner/booking-requests/" + id + "/disputes/" + did;
        // another company cannot read or post (tenant scope), and the consumer token has no partner access
        String otherBiz = business();
        mvc.perform(get(base + "/messages").with(BookingApiTest.as(otherBiz, "business"))).andExpect(status().isNotFound());
        mvc.perform(post(base + "/messages").with(BookingApiTest.as(otherBiz, "business")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Чужой\"}")).andExpect(status().isNotFound());
        mvc.perform(get(base + "/messages").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isForbidden());
        // the owning business posts as `business`; a retry with the same client id replays without duplicating
        String mid = UUID.randomUUID().toString();
        String post = "{\"id\":\"" + mid + "\",\"body\":\"Компания на связи, мастер выедет на осмотр\"}";
        mvc.perform(post(base + "/messages").with(BookingApiTest.as(j.business(), "business")).contentType("application/json").content(post))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("business"))
                .andExpect(jsonPath("$.body").value("Компания на связи, мастер выедет на осмотр"));
        mvc.perform(post(base + "/messages").with(BookingApiTest.as(j.business(), "business")).contentType("application/json").content(post))
                .andExpect(status().isOk());
        mvc.perform(get(base + "/messages").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1));
        // partner photo reserve/confirm/attach/view mirrors the consumer trio
        String r = mvc.perform(post(base + "/photos").with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isCreated())
                .andReturn().getResponse().getContentAsString();
        String pid = BookingApiTest.JSON.readTree(r).get("photo").get("id").asString();
        mvc.perform(post(base + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isConflict());
        STORED.add("dispute-photos/" + did + "/" + pid);
        mvc.perform(post(base + "/photos/" + pid + "/confirm").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("uploaded"));
        mvc.perform(post(base + "/messages").with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Фото узла после ремонта\",\"photoIds\":[\"" + pid + "\"]}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.photos.length()").value(1)).andExpect(jsonPath("$.photos[0].id").value(pid));
        mvc.perform(get(base + "/photos/" + pid + "/view").with(BookingApiTest.as(j.business(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.url").value("https://storage.test/view/dispute-photos/" + did + "/" + pid));
        mvc.perform(get("/api/v1/booking-requests/" + id + "/disputes/" + did + "/photos/" + pid + "/view").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk());
        // deciding the dispute freezes partner posting and reserving
        mvc.perform(post("/api/v1/control/disputes/" + did + "/resolve").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"outcome\":\"resolved\",\"resolution\":\"Мастер устранит по гарантии\"}")).andExpect(status().isOk());
        mvc.perform(post(base + "/messages").with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                .content("{\"id\":\"" + UUID.randomUUID() + "\",\"body\":\"Уже поздно\"}")).andExpect(status().isConflict());
        mvc.perform(post(base + "/photos").with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":4096}")).andExpect(status().isConflict());
    }

    @Test void pendingCardCarriesDecisionDeadlineAndAutoDeclinedAfterExpiry() throws Exception {
        String biz = business();
        UUID offer = offer(biz, "Дедлайн " + uid());
        String client = "c-" + uid();
        JsonNode created = order(client, offer, 6, 9);
        String id = created.get("id").asString();
        JsonNode item = null;
        for (JsonNode it : list(client, "?tab=active").get("items")) {
            if (id.equals(it.get("id").asString())) item = it;
        }
        assertThat(item).as("pending card found").isNotNull();
        assertThat(item.get("decisionDeadline").isNull()).isFalse();
        assertThat(item.get("autoDeclined").asBoolean()).isFalse();
        jdbc.sql("UPDATE booking_request SET decision_deadline_at = now() - interval '1 minute' WHERE id = :id")
                .param("id", UUID.fromString(id)).update();
        bookings.expireDueDecisions();
        JsonNode cancelledItem = null;
        for (JsonNode it : list(client, "?tab=cancelled").get("items")) {
            if (id.equals(it.get("id").asString())) cancelledItem = it;
        }
        assertThat(cancelledItem).as("cancelled card found").isNotNull();
        assertThat(cancelledItem.get("status").asString()).isEqualTo("declined");
        assertThat(cancelledItem.get("autoDeclined").asBoolean()).isTrue();
        assertThat(cancelledItem.get("decisionDeadline").isNull()).isTrue();
    }
}
