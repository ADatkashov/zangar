package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

import java.sql.DriverManager;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.CyclicBarrier;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

/**
 * Parallel requests released by a barrier. Which request wins is not fixed; the database state must be valid for
 * every winner. Races are repeated over several bookings so that different interleavings occur.
 */
// A one-day cancel window: the usual fixtures (two days ahead) stay outside it, the window test moves a visit inside.
@TestPropertySource(properties = "zangar.booking.cancel-window=P1D")
class BookingConcurrencyApiTest extends BookingTestBase {
    private static final int THREADS = 8;
    private static final List<String> TIMES = List.of("09:00", "11:00", "13:00", "15:00", "17:00");

    private record Fixture(Salon salon, String master, String cut) {}

    private record Response(int status, String body) {}

    private Fixture fixture() throws Exception {
        Salon salon = salon("Race");
        String master = specialist(salon, "Ada");
        jdbc.sql("UPDATE specialist SET subject = 'race-pro' WHERE id = CAST(:id AS uuid)").param("id", master).update();
        return new Fixture(salon, master, service(salon, "Cut", 5000, 60, 0));
    }

    // Payment

    @Test
    void parallelMethodChoiceAndClaimsRecordOneOfEach() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = completed(f, round);
            assertThat(race(THREADS, i -> choose(id, round(id), "transfer"))).extracting(Response::status).containsOnly(200);
            assertThat(race(THREADS, i -> claim(id, round(id)))).extracting(Response::status).containsOnly(200);
            assertThat(payment(id)).isEqualTo("processing|0|5000|unconfirmed");
            assertThat(paymentActions(id)).containsExactly("method_selected", "claimed");
        }
    }

    @Test
    void parallelConfirmationsPayAVisitExactlyOnce() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = completed(f, round);
            boolean claimed = round % 2 == 0; // cash is also confirmed without any claim
            if (claimed) {
                ok(choose(id, round(id), "transfer"));
                ok(claim(id, round(id)));
            }
            assertThat(race(THREADS, i -> confirm(f, id, claimed ? null : "cash")))
                    .extracting(Response::status).containsOnly(200);
            assertThat(payment(id)).isEqualTo("succeeded|0|5000|confirmed");
            assertThat(paymentActions(id)).filteredOn("confirmed"::equals).hasSize(1);
        }
    }

    @Test
    void confirmRacingRejectAlwaysEndsPaidAndFinal() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = completed(f, round);
            ok(choose(id, round(id), "transfer"));
            ok(claim(id, round(id)));

            List<Response> responses = race(THREADS, i -> i % 2 == 0 ? confirm(f, id, null) : reject(f, id));

            for (int i = 0; i < responses.size(); i++) {
                if (i % 2 == 0) assertThat(responses.get(i).status()).isEqualTo(200);
                else assertThat(responses.get(i).status()).isIn(200, 409);
            }
            assertThat(payment(id)).isEqualTo("succeeded|0|5000|confirmed");
            assertThat(paymentActions(id)).containsSubsequence("method_selected", "claimed", "confirmed").endsWith("confirmed");
            assertThat(paymentActions(id)).filteredOn("confirmed"::equals).hasSize(1);
            assertThat(paymentActions(id)).filteredOn("rejected"::equals).hasSizeLessThanOrEqualTo(1);
        }
    }

    @Test
    void claimRacingRejectNeverLooksPaid() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = completed(f, round);
            ok(choose(id, round(id), "transfer"));
            ok(claim(id, round(id)));
            String consumer = round(id);

            List<Response> responses = race(THREADS, i -> i % 2 == 0 ? claim(id, consumer) : reject(f, id));

            assertThat(responses).extracting(Response::status).containsOnly(200);
            String state = payment(id);
            assertThat(state).isIn("processing|0|5000|unconfirmed", "disputed|0|5000|unconfirmed");
            List<String> actions = paymentActions(id);
            // Rejections and repeated claims strictly alternate; a repeat of either one records nothing.
            for (int i = 2; i < actions.size(); i++) {
                assertThat(actions.get(i)).isEqualTo(i % 2 == 0 ? "rejected" : "claimed");
            }
            assertThat(actions).startsWith("method_selected", "claimed", "rejected");
            // The stored status is exactly what the last history entry says.
            assertThat(actions.getLast()).isEqualTo(state.startsWith("processing") ? "claimed" : "rejected");
        }
    }

    @Test
    void methodChangeRacingClaimKeepsTheClaimedMethod() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = completed(f, round);
            String consumer = round(id);
            ok(choose(id, consumer, "transfer"));

            List<Response> responses = race(2, i -> i == 0 ? claim(id, consumer) : choose(id, consumer, "cash"));

            assertThat(responses.get(0).status()).isEqualTo(200);
            assertThat(responses.get(1).status()).isIn(200, 409);
            String method = column("SELECT method FROM appointment_payment WHERE appointment_id = CAST(:id AS uuid)", id);
            assertThat(method).isEqualTo(responses.get(1).status() == 200 ? "cash" : "transfer");
            assertThat(column("SELECT method FROM appointment_payment_event WHERE appointment_id = CAST(:id AS uuid) "
                    + "AND action = 'claimed'", id)).isEqualTo(method);
            assertThat(payment(id)).isEqualTo("processing|0|5000|unconfirmed");
        }
    }

    // Booking and lifecycle

    @Test
    void parallelRetriesWithOneIdempotencyKeyCreateOneBooking() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String consumer = "retry-" + round;
            String content = bookingJson(f.cut(), f.master(), slot(TIMES.get(round)));

            List<Response> responses = race(THREADS, i -> keyed(consumer, "retry-key-01", content));

            assertThat(responses).extracting(Response::status).containsOnly(201);
            assertThat(responses).extracting(r -> JSON.readTree(r.body()).get("id").asString()).containsOnly(
                    column("SELECT id::text FROM appointment_request WHERE consumer_subject = :id", consumer));
            assertThat(column("SELECT count(*)::text FROM appointment_event e JOIN appointment_request a "
                    + "ON a.id = e.appointment_id WHERE a.consumer_subject = :id", consumer)).isEqualTo("1");
        }
    }

    @Test
    void oneKeyWithTwoDifferentRequestsBooksOnlyOneOfThem() throws Exception {
        Fixture f = fixture();
        String first = bookingJson(f.cut(), f.master(), slot("10:00"));
        String second = bookingJson(f.cut(), f.master(), slot("14:00"));

        List<Response> responses = race(THREADS, i -> keyed("reuser", "reused-key-1", i % 2 == 0 ? first : second));

        assertThat(responses).filteredOn(r -> r.status() == 201).hasSize(THREADS / 2);
        assertThat(responses).filteredOn(r -> r.status() == 422).hasSize(THREADS / 2);
        assertThat(column("SELECT count(*)::text FROM appointment_request WHERE consumer_subject = :id", "reuser"))
                .isEqualTo("1");
    }

    @Test
    void clientCancelRacingSpecialistStartHasExactlyOneWinner() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = booked(f, round);
            ok(partner(f, id, "confirm"));
            ok(pro(id, "accept"));
            String consumer = round(id);

            List<Response> responses = race(2, i -> i == 0 ? cancel(id, consumer) : pro(id, "start"));

            assertThat(responses).extracting(Response::status).containsExactlyInAnyOrder(200, 409);
            boolean cancelled = responses.get(0).status() == 200;
            assertThat(state(id)).isEqualTo(cancelled ? "cancelled" : "in_progress");
            assertThat(history(id)).containsExactly("->pending", "pending>assigned", "assigned>accepted",
                    cancelled ? "accepted>cancelled" : "accepted>in_progress");
            assertThat(version(id)).isEqualTo(3);
        }
    }

    @Test
    void clientCancelRacingSalonStartHasExactlyOneWinner() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = booked(f, round);
            ok(partner(f, id, "confirm"));
            String consumer = round(id);

            List<Response> responses = race(2, i -> i == 0 ? cancel(id, consumer) : partner(f, id, "start"));

            assertThat(responses).extracting(Response::status).containsExactlyInAnyOrder(200, 409);
            boolean cancelled = responses.get(0).status() == 200;
            assertThat(state(id)).isEqualTo(cancelled ? "cancelled" : "in_progress");
            assertThat(history(id)).containsExactly("->pending", "pending>assigned",
                    cancelled ? "assigned>cancelled" : "assigned>in_progress");
            assertThat(version(id)).isEqualTo(2);
        }
    }

    @Test
    void clientCancelRacingSalonConfirmAlwaysEndsCancelledAndFreesTheSlot() throws Exception {
        Fixture f = fixture();
        for (int round = 0; round < TIMES.size(); round++) {
            String id = booked(f, round);
            String consumer = round(id);

            List<Response> responses = race(2, i -> i == 0 ? cancel(id, consumer) : partner(f, id, "confirm"));

            // A confirmed visit may still be cancelled, so the client's cancellation succeeds in either order.
            assertThat(responses.get(0).status()).isEqualTo(200);
            assertThat(responses.get(1).status()).isIn(200, 409);
            assertThat(state(id)).isEqualTo("cancelled");
            boolean confirmedFirst = responses.get(1).status() == 200;
            assertThat(history(id)).containsExactlyElementsOf(confirmedFirst
                    ? List.of("->pending", "pending>assigned", "assigned>cancelled")
                    : List.of("->pending", "pending>cancelled"));
            assertThat(version(id)).isEqualTo(confirmedFirst ? 2 : 1);
            book("next-" + round, f.cut(), f.master(), slot(TIMES.get(round)));
        }
    }

    @Test
    void repeatedParallelLifecycleActionsMoveAVisitOnce() throws Exception {
        Fixture f = fixture();
        String id = booked(f, 0);
        assertOneWinner(i -> partner(f, id, "confirm"));
        assertOneWinner(i -> pro(id, "accept"));
        assertOneWinner(i -> i % 2 == 0 ? pro(id, "start") : partner(f, id, "start"));
        assertOneWinner(i -> i % 2 == 0 ? pro(id, "complete") : partner(f, id, "complete"));
        assertThat(history(id)).containsExactly("->pending", "pending>assigned", "assigned>accepted",
                "accepted>in_progress", "in_progress>completed");
        assertThat(version(id)).isEqualTo(4);
    }

    @Test
    void parallelCancellationsRecordOneCancellation() throws Exception {
        Fixture f = fixture();
        String id = booked(f, 0);
        String consumer = round(id);
        assertOneWinner(i -> cancel(id, consumer));
        assertThat(history(id)).containsExactly("->pending", "pending>cancelled");
    }

    @Test
    void parallelCompletionReviewAndPublicationStaySingle() throws Exception {
        Fixture f = fixture();
        String id = completed(f, 0);
        String consumer = round(id);
        String base = "/api/v1/consumer/appointments/" + id;

        assertThat(race(THREADS, i -> post(base + "/confirm-completion").with(as(consumer, "consumer"))))
                .extracting(Response::status).containsOnly(200);
        List<Response> reviews = race(THREADS, i -> post(base + "/review").with(as(consumer, "consumer"))
                .contentType("application/json").content("{\"rating\":5}"));
        assertThat(reviews).filteredOn(r -> r.status() == 201).hasSize(1);
        assertThat(reviews).filteredOn(r -> r.status() == 409).hasSize(THREADS - 1)
                .allSatisfy(r -> assertThat(r.body()).contains("review_exists"));
        String review = column("SELECT id::text FROM review WHERE appointment_id = CAST(:id AS uuid)", id);
        assertThat(race(THREADS, i -> put("/api/v1/control/reviews/" + review + "/publication").with(control())
                .contentType("application/json").content("{\"published\":true}")))
                .extracting(Response::status).containsOnly(200);

        assertThat(column("SELECT count(*)::text FROM completion_confirmation WHERE appointment_id = CAST(:id AS uuid)", id))
                .isEqualTo("1");
        assertThat(column("SELECT count(*)::text FROM control_audit_log WHERE action = 'review.published' "
                + "AND target_id::text = :id", review)).isEqualTo("1");
    }

    // A change that commits while the cancellation is already on its way

    @Test
    void cancelRecordsTheStatusItReallyReplaced() throws Exception {
        Fixture f = fixture();
        String[][] changes = {{"pending", "confirmed"}, {"confirmed", "assigned"}, {"assigned", "accepted"}};
        for (int round = 0; round < changes.length; round++) {
            String from = changes[round][0];
            String to = changes[round][1];
            String id = booked(f, round);
            jdbc.sql("UPDATE appointment_request SET status = :status WHERE id = CAST(:id AS uuid)")
                    .param("status", from).param("id", id).update();

            Response response = cancelWhileChanging(id, to);

            assertThat(response.status()).isEqualTo(200);
            assertThat(state(id)).isEqualTo("cancelled");
            assertThat(history(id)).endsWith(to + ">cancelled");
        }
    }

    @Test
    void timedActionsAreJudgedByTheTimeAtTheMomentOfTheChange() throws Exception {
        Fixture f = fixture();
        String[][] actions = {{"salon", "start"}, {"specialist", "start"}, {"salon", "no-show"}};
        for (int round = 0; round < actions.length; round++) {
            boolean salon = "salon".equals(actions[round][0]);
            String action = actions[round][1];
            String id = booked(f, round);
            ok(partner(f, id, "confirm"));
            if (!salon) ok(pro(id, "accept"));
            jdbc.sql("UPDATE appointment_request SET slot_start = current_timestamp - interval '1 minute', "
                    + "slot_end = current_timestamp + interval '59 minutes' WHERE id = CAST(:id AS uuid)")
                    .param("id", id).update();
            String before = state(id);
            String later = "UPDATE appointment_request SET slot_start = current_timestamp + interval '%1$d days', "
                    + "slot_end = current_timestamp + interval '%1$d days 1 hour', version = version + 1 "
                    + "WHERE id = CAST(? AS uuid)";

            Response response = whileChanging(later.formatted(200 + round), List.of(id),
                    salon ? partner(f, id, action) : pro(id, action));

            assertThat(response.status()).as(actions[round][0] + " " + action + ": " + response.body()).isEqualTo(409);
            assertThat(response.body()).contains("no-show".equals(action) ? "invalid_state" : "too_early");
            assertThat(state(id)).isEqualTo(before);
        }
    }

    @Test
    void cancelWindowAppliesToTheStatusAtTheTimeOfCancelling() throws Exception {
        Fixture f = fixture();
        String id = booked(f, 0);
        // Inside the one-day window: an unanswered request could still be withdrawn, a confirmed visit cannot.
        jdbc.sql("UPDATE appointment_request SET slot_start = current_timestamp + interval '1 hour', "
                        + "slot_end = current_timestamp + interval '2 hours' WHERE id = CAST(:id AS uuid)")
                .param("id", id).update();

        Response response = cancelWhileChanging(id, "confirmed");

        assertThat(response.status()).isEqualTo(409);
        assertThat(response.body()).contains("cancel_window_closed");
        assertThat(state(id)).isEqualTo("confirmed");
        assertThat(history(id)).containsExactly("->pending");
    }

    // The per-client limit of live bookings spans salons

    @Test
    void parallelBookingsAtDifferentSalonsCannotPassTheClientLimit() throws Exception {
        List<String> cuts = new ArrayList<>();
        for (int i = 0; i < 6; i++) {
            Salon salon = salon("Limit " + i);
            specialist(salon, "Ada");
            cuts.add(service(salon, "Cut", 5000, 30, 0));
        }
        for (int round = 0; round < 3; round++) {
            String consumer = "collector-" + round;
            int day = round;
            for (int i = 0; i < 9; i++) {
                book(consumer, cuts.getFirst(), null, slot(day, "%02d:%02d".formatted(9 + i / 2, i % 2 * 30)));
            }

            List<Response> responses = race(5, i -> booking(consumer,
                    bookingJson(cuts.get(i + 1), null, slot(day, "%02d:00".formatted(14 + i)))));

            assertThat(responses).filteredOn(r -> r.status() == 201).hasSize(1);
            assertThat(responses).filteredOn(r -> r.status() == 409).hasSize(4)
                    .allSatisfy(r -> assertThat(r.body()).contains("booking_limit_reached"));
            assertThat(column("SELECT count(*)::text FROM appointment_request WHERE consumer_subject = :id", consumer))
                    .isEqualTo("10");
        }
    }

    private static String slot(int extraDays, String time) {
        return OffsetDateTime.parse(slot(time)).plusDays(extraDays).toString();
    }

    private Response cancelWhileChanging(String id, String status) throws Exception {
        return whileChanging("UPDATE appointment_request SET status = ?, version = version + 1 WHERE id = CAST(? AS uuid)",
                List.of(status, id), cancel(id, round(id)));
    }

    /** Another transaction holds the visit and changes it; it commits only once the request waits for that row. */
    private Response whileChanging(String update, List<String> values, MockHttpServletRequestBuilder request)
            throws Exception {
        var pool = Executors.newSingleThreadExecutor();
        try (var connection = DriverManager.getConnection(POSTGRES.getJdbcUrl(), POSTGRES.getUsername(),
                POSTGRES.getPassword());
             var change = connection.prepareStatement(update)) {
            connection.setAutoCommit(false);
            for (int i = 0; i < values.size(); i++) change.setString(i + 1, values.get(i));
            assertThat(change.executeUpdate()).isEqualTo(1);
            var pending = CompletableFuture.supplyAsync(() -> {
                try {
                    var response = mvc.perform(request).andReturn().getResponse();
                    return new Response(response.getStatus(), response.getContentAsString());
                } catch (Exception e) {
                    throw new IllegalStateException(e);
                }
            }, pool);
            long deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(20);
            while (jdbc.sql("SELECT count(*) FROM pg_stat_activity WHERE datname = current_database() "
                    + "AND wait_event_type = 'Lock'").query(Long.class).single() == 0) {
                assertThat(pending).as("the request must wait for the other change").isNotDone();
                assertThat(System.nanoTime()).isLessThan(deadline);
                Thread.onSpinWait();
            }
            connection.commit();
            return pending.get(30, TimeUnit.SECONDS);
        } finally {
            pool.shutdownNow();
        }
    }

    // Requests

    /** Every booking of a fixture has its own consumer, known again from the appointment. */
    private String round(String id) {
        return column("SELECT consumer_subject FROM appointment_request WHERE id = CAST(:id AS uuid)", id);
    }

    private String booked(Fixture f, int round) throws Exception {
        return book("racer-" + round + "-" + UUID.randomUUID(), f.cut(), f.master(), slot(TIMES.get(round)));
    }

    private String completed(Fixture f, int round) throws Exception {
        return completed(f.salon(), "racer-" + round + "-" + UUID.randomUUID(), f.cut(), f.master(), TIMES.get(round));
    }

    private MockHttpServletRequestBuilder keyed(String consumer, String key, String content) {
        return post("/api/v1/consumer/appointments").with(as(consumer, "consumer"))
                .header("Idempotency-Key", key).contentType("application/json").content(content);
    }

    private MockHttpServletRequestBuilder cancel(String id, String consumer) {
        return post("/api/v1/consumer/appointments/" + id + "/cancel").with(as(consumer, "consumer"));
    }

    private MockHttpServletRequestBuilder partner(Fixture f, String id, String action) {
        return post("/api/v1/partner/appointments/" + id + "/" + action).with(as(f.salon().biz(), "business"));
    }

    private MockHttpServletRequestBuilder pro(String id, String action) {
        return post("/api/v1/pro/appointments/" + id + "/" + action).with(as("race-pro", "pro"));
    }

    private MockHttpServletRequestBuilder choose(String id, String consumer, String method) {
        return put("/api/v1/consumer/appointments/" + id + "/payment").with(as(consumer, "consumer"))
                .contentType("application/json").content("{\"method\":\"" + method + "\"}");
    }

    private MockHttpServletRequestBuilder claim(String id, String consumer) {
        return post("/api/v1/consumer/appointments/" + id + "/payment/claim").with(as(consumer, "consumer"));
    }

    private MockHttpServletRequestBuilder confirm(Fixture f, String id, String method) {
        String chosen = method == null ? "" : ",\"method\":\"" + method + "\"";
        return post("/api/v1/partner/appointments/" + id + "/payment/confirm").with(as(f.salon().biz(), "business"))
                .contentType("application/json").content("{\"amountTenge\":5000" + chosen + "}");
    }

    private MockHttpServletRequestBuilder reject(Fixture f, String id) {
        return post("/api/v1/partner/appointments/" + id + "/payment/reject").with(as(f.salon().biz(), "business"))
                .contentType("application/json").content("{\"reason\":\"Nothing received\"}");
    }

    // Database state

    private String column(String sql, String id) {
        return jdbc.sql(sql).param("id", id).query(String.class).single();
    }

    /** status|commission|amount|confirmation */
    private String payment(String id) {
        return column("SELECT status || '|' || commission_tenge || '|' || amount_tenge || '|' || "
                + "CASE WHEN confirmed_at IS NULL AND confirmed_by_subject IS NULL THEN 'unconfirmed' ELSE 'confirmed' END "
                + "FROM appointment_payment WHERE appointment_id = CAST(:id AS uuid)", id);
    }

    private List<String> paymentActions(String id) {
        return jdbc.sql("SELECT action FROM appointment_payment_event WHERE appointment_id = CAST(:id AS uuid) ORDER BY id")
                .param("id", id).query(String.class).list();
    }

    private String state(String id) {
        return column("SELECT status FROM appointment_request WHERE id = CAST(:id AS uuid)", id);
    }

    private int version(String id) {
        return Integer.parseInt(column("SELECT version::text FROM appointment_request WHERE id = CAST(:id AS uuid)", id));
    }

    /** from&gt;to of every recorded step, in order. */
    private List<String> history(String id) {
        return jdbc.sql("SELECT coalesce(from_status, '-') || '>' || to_status FROM appointment_event "
                        + "WHERE appointment_id = CAST(:id AS uuid) ORDER BY id")
                .param("id", id).query(String.class).list();
    }

    // Racing

    private interface Request {
        MockHttpServletRequestBuilder build(int index);
    }

    private void assertOneWinner(Request request) throws Exception {
        List<Response> responses = race(THREADS, request);
        assertThat(responses).filteredOn(r -> r.status() == 200).hasSize(1);
        assertThat(responses).filteredOn(r -> r.status() == 409).hasSize(THREADS - 1)
                .allSatisfy(r -> assertThat(r.body()).contains("invalid_state"));
    }

    private List<Response> race(int threads, Request request) throws Exception {
        // Built before the threads start: builders may read the database.
        List<MockHttpServletRequestBuilder> requests = new ArrayList<>();
        for (int i = 0; i < threads; i++) requests.add(request.build(i));
        var pool = Executors.newFixedThreadPool(threads);
        var barrier = new CyclicBarrier(threads);
        try {
            List<Callable<Response>> calls = new ArrayList<>();
            for (MockHttpServletRequestBuilder prepared : requests) {
                calls.add(() -> {
                    barrier.await(30, TimeUnit.SECONDS);
                    var response = mvc.perform(prepared).andReturn().getResponse();
                    return new Response(response.getStatus(), response.getContentAsString());
                });
            }
            List<Response> responses = new ArrayList<>();
            for (var future : pool.invokeAll(calls, 60, TimeUnit.SECONDS)) responses.add(future.get());
            return responses;
        } finally {
            pool.shutdownNow();
        }
    }
}
