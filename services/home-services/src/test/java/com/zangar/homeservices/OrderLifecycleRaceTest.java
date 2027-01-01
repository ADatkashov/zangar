package com.zangar.homeservices;

import com.zangar.homeservices.Races.Reply;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * The order state machine under concurrency: exactly one transition wins, and it leaves exactly one audit event and
 * one push outbox row. Both queueing orders are forced for every pair.
 */
@SpringBootTest
@AutoConfigureMockMvc
class OrderLifecycleRaceTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final String LOCK_ORDER = "SELECT id FROM booking_request WHERE id = ? FOR UPDATE";

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private record Order(String business, String pro, String client, UUID specialist, UUID offer, UUID id) {}

    private String send(MockHttpServletRequestBuilder request, int expected) throws Exception {
        return mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
    }

    private UUID idOf(String body) throws Exception {
        return UUID.fromString(BookingApiTest.JSON.readTree(body).get("id").asString());
    }

    /** A company with one specialist and one offer, plus a push device for each of the three people. */
    private Order supplier() throws Exception {
        ensureCity("race-city");
        String uid = BookingApiTest.uid();
        String biz = "biz-" + uid, pro = "pro-" + uid, client = "c-" + uid;
        UUID partner = idOf(send(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"R " + biz + "\",\"memberSubject\":\"" + biz + "\"}"), 201));
        UUID specialist = idOf(send(post("/api/v1/control/partners/" + partner + "/specialists").with(BookingApiTest.control())
                .contentType("application/json").content("{\"name\":\"М " + pro + "\",\"memberSubject\":\"" + pro + "\"}"), 201));
        UUID offer = idOf(send(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("""
                        {"city":"race-city","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                         "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}"""), 201));
        device(client, "client");
        device(biz, "business");
        device(pro, "pro");
        return new Order(biz, pro, client, specialist, offer, null);
    }

    private void device(String subject, String app) {
        jdbc.sql("INSERT INTO notification_device(id, subject, app, installation_id, token, locale) VALUES (:i, :s, :a, :n, :t, 'ru')")
                .param("i", UUID.randomUUID()).param("s", subject).param("a", app).param("n", UUID.randomUUID())
                .param("t", "race-token-" + UUID.randomUUID()).update();
    }

    private static String createBody(Order o, int day, int hour, String note) {
        return """
                {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"%s"}"""
                .formatted(o.offer(), BookingApiTest.slot(day, hour), note);
    }

    /** pending, confirmed, assigned, accepted, en_route or arrived. */
    private Order orderAt(String stage, int day) throws Exception {
        Order s = supplier();
        UUID id = idOf(send(post("/api/v1/booking-requests").with(BookingApiTest.as(s.client(), "consumer"))
                .header("Idempotency-Key", "k-" + BookingApiTest.uid()).contentType("application/json")
                .content(createBody(s, day, 10, "x")), 201));
        Order o = new Order(s.business(), s.pro(), s.client(), s.specialist(), s.offer(), id);
        List<String> path = List.of("pending", "confirmed", "assigned", "accepted", "en_route", "arrived");
        int target = path.indexOf(stage);
        if (target >= 1) send(business(o, "confirm"), 200);
        if (target >= 2) send(assign(o), 200);
        if (target >= 3) send(pro(o, "accept"), 200);
        if (target >= 4) send(pro(o, "depart"), 200);
        if (target >= 5) send(pro(o, "arrive"), 200);
        return o;
    }

    private MockHttpServletRequestBuilder cancel(Order o) {
        return post("/api/v1/booking-requests/" + o.id() + "/cancel").with(BookingApiTest.as(o.client(), "consumer"));
    }

    private MockHttpServletRequestBuilder business(Order o, String action) {
        return post("/api/v1/partner/booking-requests/" + o.id() + "/" + action).with(BookingApiTest.as(o.business(), "business"));
    }

    private MockHttpServletRequestBuilder assign(Order o) {
        return business(o, "assign").contentType("application/json").content("{\"specialistId\":\"" + o.specialist() + "\"}");
    }

    private MockHttpServletRequestBuilder pro(Order o, String action) {
        return post("/api/v1/pro/jobs/" + o.id() + "/" + action).with(BookingApiTest.as(o.pro(), "pro"));
    }

    private List<Reply> queued(Order o, MockHttpServletRequestBuilder first, MockHttpServletRequestBuilder second) throws Exception {
        return Races.queued(LOCK_ORDER, o.id(), Races.call(mvc, first), Races.call(mvc, second));
    }

    private String orderStatus(Order o) {
        return jdbc.sql("SELECT status FROM booking_request WHERE id = :i").param("i", o.id()).query(String.class).single();
    }

    private long events(Order o, String action) {
        return jdbc.sql("SELECT count(*) FROM booking_event WHERE booking_id = :i AND action = :a")
                .param("i", o.id()).param("a", action).query(Long.class).single();
    }

    private long pushes(Order o, String app, String action) {
        return jdbc.sql("SELECT count(*) FROM notification_outbox WHERE booking_id = :i AND app = :p AND action = :a")
                .param("i", o.id()).param("p", app).param("a", action).query(Long.class).single();
    }

    /** "from>to" of the order's only audit event for this action. */
    private String change(Order o, String action) {
        return jdbc.sql("SELECT from_status || '>' || to_status FROM booking_event WHERE booking_id = :i AND action = :a")
                .param("i", o.id()).param("a", action).query(String.class).single();
    }

    private static List<Integer> codes(List<Reply> replies) {
        return replies.stream().map(Reply::status).toList();
    }

    @Test void cancelQueuedBeforeDepartWins() throws Exception {
        Order o = orderAt("accepted", 2);
        assertThat(codes(queued(o, cancel(o), pro(o, "depart")))).containsExactly(200, 409);
        assertThat(orderStatus(o)).isEqualTo("cancelled");
        assertThat(events(o, "cancel")).isEqualTo(1);
        assertThat(events(o, "depart")).isZero();
        assertThat(pushes(o, "pro", "cancel")).isEqualTo(1);
        assertThat(pushes(o, "client", "depart")).isZero();
    }

    @Test void departQueuedBeforeCancelWins() throws Exception {
        Order o = orderAt("accepted", 3);
        assertThat(codes(queued(o, pro(o, "depart"), cancel(o)))).containsExactly(200, 409);
        assertThat(orderStatus(o)).isEqualTo("en_route");
        assertThat(events(o, "depart")).isEqualTo(1);
        assertThat(events(o, "cancel")).isZero();
        assertThat(pushes(o, "client", "depart")).isEqualTo(1);
        assertThat(pushes(o, "pro", "cancel")).isZero();
    }

    @Test void clientCancelNeverBeatsAStartOfWork() throws Exception {
        Order o = orderAt("arrived", 4);
        var replies = Races.parallel(List.of(Races.call(mvc, cancel(o)), Races.call(mvc, pro(o, "start"))));
        assertThat(codes(replies)).containsExactly(409, 200);
        assertThat(orderStatus(o)).isEqualTo("in_progress");
        assertThat(events(o, "start")).isEqualTo(1);
        assertThat(events(o, "cancel")).isZero();
    }

    @Test void cancelQueuedBeforeConfirmRefusesTheConfirm() throws Exception {
        Order o = orderAt("pending", 5);
        assertThat(codes(queued(o, cancel(o), business(o, "confirm")))).containsExactly(200, 409);
        assertThat(orderStatus(o)).isEqualTo("cancelled");
        assertThat(events(o, "cancel")).isEqualTo(1);
        assertThat(events(o, "confirm")).isZero();
        assertThat(pushes(o, "client", "confirm")).isZero();
        assertThat(pushes(o, "business", "cancel")).isEqualTo(1);
    }

    @Test void confirmQueuedBeforeCancelIsFollowedByTheCancel() throws Exception {
        Order o = orderAt("pending", 6);
        assertThat(codes(queued(o, business(o, "confirm"), cancel(o)))).containsExactly(200, 200);
        assertThat(orderStatus(o)).isEqualTo("cancelled");
        assertThat(change(o, "confirm")).isEqualTo("pending>confirmed");
        assertThat(change(o, "cancel")).isEqualTo("confirmed>cancelled");
        assertThat(pushes(o, "client", "confirm")).isEqualTo(1);
        assertThat(pushes(o, "business", "cancel")).isEqualTo(1);
    }

    @Test void cancelQueuedBeforeAssignLeavesNobodyAssigned() throws Exception {
        Order o = orderAt("confirmed", 7);
        assertThat(codes(queued(o, cancel(o), assign(o)))).containsExactly(200, 409);
        assertThat(orderStatus(o)).isEqualTo("cancelled");
        assertThat(jdbc.sql("SELECT count(*) FROM booking_request WHERE id = :i AND specialist_id IS NULL")
                .param("i", o.id()).query(Long.class).single()).isEqualTo(1);
        assertThat(events(o, "assign")).isZero();
        assertThat(pushes(o, "pro", "assign")).isZero();
    }

    @Test void assignQueuedBeforeCancelIsFollowedByTheCancel() throws Exception {
        Order o = orderAt("confirmed", 8);
        assertThat(codes(queued(o, assign(o), cancel(o)))).containsExactly(200, 200);
        assertThat(orderStatus(o)).isEqualTo("cancelled");
        assertThat(events(o, "assign")).isEqualTo(1);
        assertThat(events(o, "cancel")).isEqualTo(1);
        assertThat(pushes(o, "pro", "assign")).isEqualTo(1);
        assertThat(pushes(o, "pro", "cancel")).isEqualTo(1);
    }

    @Test void cancelQueuedBehindAReassignmentRecordsTheStatusItReplaced() throws Exception {
        Order o = orderAt("accepted", 11);
        assertThat(codes(queued(o, assign(o), cancel(o)))).containsExactly(200, 200);
        assertThat(jdbc.sql("SELECT from_status || '>' || to_status FROM booking_event WHERE booking_id = :i ORDER BY id DESC LIMIT 2")
                .param("i", o.id()).query(String.class).list()).containsExactly("assigned>cancelled", "accepted>assigned");
    }

    @Test void rescheduleQueuedBehindAConfirmationKeepsTheOrderConfirmed() throws Exception {
        Order o = orderAt("pending", 12);
        var reschedule = post("/api/v1/booking-requests/" + o.id() + "/reschedule").with(BookingApiTest.as(o.client(), "consumer"))
                .contentType("application/json").content("{\"slot\":\"" + BookingApiTest.slot(12, 11) + "\"}");
        assertThat(codes(queued(o, business(o, "confirm"), reschedule))).containsExactly(200, 200);
        assertThat(orderStatus(o)).isEqualTo("confirmed");
        assertThat(change(o, "reschedule")).isEqualTo("confirmed>confirmed");
    }

    @Test void repeatedParallelDepartsTransitionOnce() throws Exception {
        Order o = orderAt("accepted", 9);
        List<Callable<Reply>> taps = new ArrayList<>();
        for (int i = 0; i < 6; i++) taps.add(Races.call(mvc, pro(o, "depart")));
        assertThat(codes(Races.parallel(taps))).containsExactlyInAnyOrder(200, 409, 409, 409, 409, 409);
        assertThat(events(o, "depart")).isEqualTo(1);
        assertThat(pushes(o, "client", "depart")).isEqualTo(1);
    }

    /** Same key, same body in parallel is covered by CheckoutApiTest; here the bodies differ. */
    @Test void oneIdempotencyKeyWithDifferentBodiesInParallelCreatesOneOrder() throws Exception {
        Order s = supplier();
        String key = "key-" + BookingApiTest.uid();
        List<Callable<Reply>> calls = new ArrayList<>();
        for (int i = 0; i < 4; i++) {
            calls.add(Races.call(mvc, post("/api/v1/booking-requests").with(BookingApiTest.as(s.client(), "consumer"))
                    .header("Idempotency-Key", key).contentType("application/json").content(createBody(s, 10, 9 + i, "n" + i))));
        }
        var replies = Races.parallel(calls);
        assertThat(codes(replies)).containsExactlyInAnyOrder(201, 422, 422, 422);
        assertThat(jdbc.sql("SELECT count(*) FROM booking_request WHERE consumer_subject = :c")
                .param("c", s.client()).query(Long.class).single()).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM booking_event e JOIN booking_request b ON b.id = e.booking_id"
                + " WHERE b.consumer_subject = :c AND e.action = 'create'").param("c", s.client()).query(Long.class).single()).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM notification_outbox WHERE subject = :s AND action = 'create'")
                .param("s", s.business()).query(Long.class).single()).isEqualTo(1);
    }
}
