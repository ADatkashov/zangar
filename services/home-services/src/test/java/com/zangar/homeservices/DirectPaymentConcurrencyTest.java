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
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Direct payment (ADR 019) under concurrency: one confirmation, one history event, consistent amounts and returns. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = "zangar.payments.mode=direct")
class DirectPaymentConcurrencyTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final String LOCK_ORDER = "SELECT id FROM booking_request WHERE id = ? FOR UPDATE";
    private static final String LOCK_INTENT = "SELECT id FROM payment_intent WHERE id = ? FOR UPDATE";

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode send(MockHttpServletRequestBuilder request, int expected) throws Exception {
        String text = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
        return text.isEmpty() ? null : BookingApiTest.JSON.readTree(text);
    }

    private static MockHttpServletRequestBuilder json(MockHttpServletRequestBuilder request, String body) {
        return request.contentType("application/json").content(body);
    }

    /** A completed, client-confirmed job with an approved 15000 estimate and no payment yet. */
    private JobFlow.Job completed(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        var pro = BookingApiTest.as(j.pro(), "pro");
        var client = BookingApiTest.as(j.client(), "consumer");
        send(post("/api/v1/pro/jobs/" + j.id() + "/start").with(pro), 200);
        send(json(post("/api/v1/pro/jobs/" + j.id() + "/estimates"),
                "{\"kind\":\"estimate\",\"title\":\"Работа\",\"amountTenge\":15000}").with(pro), 201);
        JsonNode est = send(get("/api/v1/me/orders/" + j.id() + "/documents/estimate").with(client), 200);
        send(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + est.get("lines").get(0).get("id").asString() + "/approve")
                .with(client), 200);
        send(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(pro), 200);
        send(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion").with(client), 200);
        return j;
    }

    private UUID choose(JobFlow.Job j) throws Exception {
        return UUID.fromString(send(json(post("/api/v1/me/orders/" + j.id() + "/payment-intents"), "{\"method\":\"cash\"}")
                .header("Idempotency-Key", "d-" + BookingApiTest.uid()).with(BookingApiTest.as(j.client(), "consumer")), 201)
                .get("id").asString());
    }

    /** The client has reported the payment; the business has to decide. */
    private UUID claimed(JobFlow.Job j) throws Exception {
        UUID intent = choose(j);
        send(post("/api/v1/me/payments/" + intent + "/claim").with(BookingApiTest.as(j.client(), "consumer")), 200);
        return intent;
    }

    private MockHttpServletRequestBuilder confirm(JobFlow.Job j) {
        return json(post("/api/v1/partner/orders/" + j.id() + "/payment/confirm"), "{\"amountTenge\":15000,\"method\":\"cash\"}")
                .with(BookingApiTest.as(j.business(), "business"));
    }

    private MockHttpServletRequestBuilder reject(JobFlow.Job j) {
        return json(post("/api/v1/partner/orders/" + j.id() + "/payment/reject"), "{\"reason\":\"Не поступили\"}")
                .with(BookingApiTest.as(j.business(), "business"));
    }

    private MockHttpServletRequestBuilder refund(UUID intent, UUID key) {
        return json(post("/api/v1/control/finance/payments/" + intent + "/refund"), "{\"amountTenge\":15000,\"reason\":\"Возврат клиенту\"}")
                .header("Idempotency-Key", key.toString()).with(BookingApiTest.control());
    }

    private MockHttpServletRequestBuilder decide(String dispute, UUID key) {
        return json(post("/api/v1/control/dispute-cases/" + dispute + "/decision"),
                "{\"outcome\":\"resolved\",\"resolution\":\"Вернуть всю сумму\",\"refundTenge\":15000}")
                .header("Idempotency-Key", key.toString()).with(BookingApiTest.control());
    }

    private String dispute(JobFlow.Job j) throws Exception {
        return send(json(post("/api/v1/booking-requests/" + j.id() + "/disputes"), "{\"reason\":\"quality\",\"description\":\"Течёт снова\"}")
                .with(BookingApiTest.as(j.client(), "consumer")), 201).get("id").asString();
    }

    private String paymentStatus(UUID intent) {
        return jdbc.sql("SELECT status FROM payment_intent WHERE id = :i").param("i", intent).query(String.class).single();
    }

    private long history(UUID intent, String type) {
        return jdbc.sql("SELECT count(*) FROM payment_event WHERE intent_id = :i AND type = :t")
                .param("i", intent).param("t", type).query(Long.class).single();
    }

    private long timeline(JobFlow.Job j, String action) {
        return jdbc.sql("SELECT count(*) FROM booking_event WHERE booking_id = :i AND action = :a")
                .param("i", j.id()).param("a", action).query(Long.class).single();
    }

    private long returns(UUID intent) {
        return jdbc.sql("SELECT count(*) FROM payment_return WHERE intent_id = :i").param("i", intent).query(Long.class).single();
    }

    private long returnedTenge(UUID intent) {
        return jdbc.sql("SELECT coalesce(sum(amount_tenge), 0) FROM payment_return WHERE intent_id = :i AND state <> 'cancelled'")
                .param("i", intent).query(Long.class).single();
    }

    private String disputeStatus(String dispute) {
        return jdbc.sql("SELECT status FROM dispute WHERE id = :i").param("i", UUID.fromString(dispute)).query(String.class).single();
    }

    private static List<Integer> codes(List<Reply> replies) {
        return replies.stream().map(Reply::status).toList();
    }

    @Test void confirmQueuedBeforeRejectWins() throws Exception {
        JobFlow.Job j = completed(2);
        UUID intent = claimed(j);
        var replies = Races.queued(LOCK_ORDER, j.id(), Races.call(mvc, confirm(j)), Races.call(mvc, reject(j)));
        assertThat(codes(replies)).containsExactly(200, 409);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(history(intent, "payment.confirmed")).isEqualTo(1);
        assertThat(history(intent, "payment.rejected")).isZero();
        assertThat(timeline(j, "payment_confirmed")).isEqualTo(1);
        assertThat(timeline(j, "payment_rejected")).isZero();
    }

    @Test void confirmAfterAQueuedRejectStillEndsPaidOnce() throws Exception {
        JobFlow.Job j = completed(3);
        UUID intent = claimed(j);
        var replies = Races.queued(LOCK_ORDER, j.id(), Races.call(mvc, reject(j)), Races.call(mvc, confirm(j)));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(history(intent, "payment.rejected")).isEqualTo(1);
        assertThat(history(intent, "payment.confirmed")).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM payment_intent WHERE id = :i AND rejection_reason IS NULL AND rejected_at IS NULL")
                .param("i", intent).query(Long.class).single()).isEqualTo(1);
    }

    @Test void parallelBusinessAndSpecialistConfirmationsRecordOne() throws Exception {
        JobFlow.Job j = completed(4);
        UUID intent = claimed(j);
        send(json(put("/api/v1/partner/payment-settings/collectors/"
                + jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :i").param("i", j.id()).query(UUID.class).single()),
                "{\"canConfirm\":true}").with(BookingApiTest.as(j.business(), "business")), 200);
        List<Callable<Reply>> calls = new ArrayList<>();
        for (int i = 0; i < 3; i++) {
            calls.add(Races.call(mvc, confirm(j)));
            calls.add(Races.call(mvc, json(post("/api/v1/pro/jobs/" + j.id() + "/payment/confirm"),
                    "{\"amountTenge\":15000,\"method\":\"cash\"}").with(BookingApiTest.as(j.pro(), "pro"))));
        }
        assertThat(codes(Races.parallel(calls))).containsOnly(200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(history(intent, "payment.confirmed")).isEqualTo(1);
        assertThat(timeline(j, "payment_confirmed")).isEqualTo(1);
    }

    @Test void parallelConfirmationsOfCashWithoutAnIntentOpenExactlyOne() throws Exception {
        JobFlow.Job j = completed(5);
        List<Callable<Reply>> calls = new ArrayList<>();
        for (int i = 0; i < 6; i++) calls.add(Races.call(mvc, confirm(j)));
        assertThat(codes(Races.parallel(calls))).containsOnly(200);
        List<UUID> intents = jdbc.sql("SELECT id FROM payment_intent WHERE order_id = :o").param("o", j.id()).query(UUID.class).list();
        assertThat(intents).hasSize(1);
        assertThat(history(intents.get(0), "payment.created")).isEqualTo(1);
        assertThat(history(intents.get(0), "payment.confirmed")).isEqualTo(1);
        assertThat(jdbc.sql("SELECT amount_tenge FROM payment_intent WHERE id = :i").param("i", intents.get(0))
                .query(Integer.class).single()).isEqualTo(15000);
    }

    @Test void controlRefundQueuedBehindTheConfirmationAsksForTheMoneyBackOnce() throws Exception {
        JobFlow.Job j = completed(6);
        UUID intent = claimed(j);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, confirm(j)), Races.call(mvc, refund(intent, UUID.randomUUID())));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(returns(intent)).isEqualTo(1);
        assertThat(returnedTenge(intent)).isEqualTo(15000);
        assertThat(history(intent, "payment.return_requested")).isEqualTo(1);
    }

    @Test void controlRefundQueuedBeforeTheConfirmationIsRefused() throws Exception {
        JobFlow.Job j = completed(7);
        UUID intent = claimed(j);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, refund(intent, UUID.randomUUID())), Races.call(mvc, confirm(j)));
        assertThat(codes(replies)).containsExactly(409, 200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(returns(intent)).isZero();
    }

    @Test void twoControlRefundsWithDifferentKeysRequestTheMoneyOnce() throws Exception {
        JobFlow.Job j = completed(8);
        UUID intent = claimed(j);
        send(confirm(j), 200);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, refund(intent, UUID.randomUUID())),
                Races.call(mvc, refund(intent, UUID.randomUUID())));
        assertThat(codes(replies)).containsExactly(200, 409);
        assertThat(returns(intent)).isEqualTo(1);
        assertThat(returnedTenge(intent)).isEqualTo(15000);
    }

    @Test void disputeRefundDuringAnUnfinishedConfirmationChangesNothingAndSucceedsOnRetry() throws Exception {
        JobFlow.Job j = completed(9);
        UUID intent = claimed(j);
        String dispute = dispute(j);
        UUID key = UUID.randomUUID();
        var replies = Races.whileHeld(LOCK_INTENT, intent, Races.call(mvc, confirm(j)), Races.call(mvc, decide(dispute, key)));
        assertThat(codes(replies)).containsExactly(200, 422);
        assertThat(disputeStatus(dispute)).isEqualTo("open");
        assertThat(returns(intent)).isZero();

        send(decide(dispute, key), 200);
        assertThat(disputeStatus(dispute)).isEqualTo("resolved");
        assertThat(returnedTenge(intent)).isEqualTo(15000);
    }

    @Test void disputeDecisionQueuedBeforeAControlRefundTakesTheWholeAmount() throws Exception {
        JobFlow.Job j = completed(10);
        UUID intent = claimed(j);
        send(confirm(j), 200);
        String dispute = dispute(j);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, decide(dispute, UUID.randomUUID())),
                Races.call(mvc, refund(intent, UUID.randomUUID())));
        assertThat(codes(replies)).containsExactly(200, 409);
        assertThat(disputeStatus(dispute)).isEqualTo("resolved");
        assertThat(returns(intent)).isEqualTo(1);
        assertThat(returnedTenge(intent)).isEqualTo(15000);
    }

    @Test void controlRefundQueuedBeforeADisputeDecisionLeavesTheDisputeOpen() throws Exception {
        JobFlow.Job j = completed(11);
        UUID intent = claimed(j);
        send(confirm(j), 200);
        String dispute = dispute(j);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, refund(intent, UUID.randomUUID())),
                Races.call(mvc, decide(dispute, UUID.randomUUID())));
        assertThat(codes(replies)).containsExactly(200, 422);
        assertThat(disputeStatus(dispute)).isEqualTo("open");
        assertThat(returns(intent)).isEqualTo(1);
        assertThat(returnedTenge(intent)).isEqualTo(15000);
        assertThat(jdbc.sql("SELECT count(*) FROM control_dispute_decision WHERE dispute_id = :d")
                .param("d", UUID.fromString(dispute)).query(Long.class).single()).isZero();
    }

    @Test void parallelRetriesOfOneDisputeDecisionRequestOneReturn() throws Exception {
        JobFlow.Job j = completed(12);
        UUID intent = claimed(j);
        send(confirm(j), 200);
        String dispute = dispute(j);
        UUID key = UUID.randomUUID();
        List<Callable<Reply>> calls = new ArrayList<>();
        for (int i = 0; i < 4; i++) calls.add(Races.call(mvc, decide(dispute, key)));
        assertThat(codes(Races.parallel(calls))).containsOnly(200);
        assertThat(returns(intent)).isEqualTo(1);
        assertThat(history(intent, "payment.return_requested")).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'dispute.resolved' AND resource_id = :d")
                .param("d", dispute).query(Long.class).single()).isEqualTo(1);
    }

    @Test void confirmationQueuedBehindAClientClaimDoesNotDeadlock() throws Exception {
        JobFlow.Job j = completed(15);
        UUID intent = choose(j);
        var replies = Races.queued(LOCK_INTENT, intent,
                Races.call(mvc, post("/api/v1/me/payments/" + intent + "/claim").with(BookingApiTest.as(j.client(), "consumer"))),
                Races.call(mvc, confirm(j)));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(history(intent, "payment.claimed")).isEqualTo(1);
        assertThat(history(intent, "payment.confirmed")).isEqualTo(1);
    }

    @Test void confirmationQueuedBehindAPaymentCancelDoesNotReviveTheCancelledAttempt() throws Exception {
        JobFlow.Job j = completed(16);
        UUID intent = choose(j);
        var replies = Races.queued(LOCK_INTENT, intent,
                Races.call(mvc, post("/api/v1/me/payments/" + intent + "/cancel").with(BookingApiTest.as(j.client(), "consumer"))),
                Races.call(mvc, confirm(j)));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(paymentStatus(intent)).isEqualTo("cancelled");
        assertThat(history(intent, "payment.confirmed")).isZero();
        UUID recorded = jdbc.sql("SELECT id FROM payment_intent WHERE order_id = :o AND id <> :i")
                .param("o", j.id()).param("i", intent).query(UUID.class).single();
        assertThat(paymentStatus(recorded)).isEqualTo("succeeded");
        assertThat(history(recorded, "payment.confirmed")).isEqualTo(1);
    }

    @Test void clientClaimQueuedBehindTheConfirmationChangesNothing() throws Exception {
        JobFlow.Job j = completed(13);
        UUID intent = choose(j);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, confirm(j)),
                Races.call(mvc, post("/api/v1/me/payments/" + intent + "/claim").with(BookingApiTest.as(j.client(), "consumer"))));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(history(intent, "payment.claimed")).isZero();
        assertThat(timeline(j, "payment_claimed")).isZero();
    }

    @Test void repeatedClaimQueuedBehindAControlRefundDoesNotDeadlock() throws Exception {
        JobFlow.Job j = completed(17);
        UUID intent = claimed(j);
        send(confirm(j), 200);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, refund(intent, UUID.randomUUID())),
                Races.call(mvc, post("/api/v1/me/payments/" + intent + "/claim").with(BookingApiTest.as(j.client(), "consumer"))));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(returns(intent)).isEqualTo(1);
    }

    @Test void parallelRetriesOfOneControlRefundRequestOneReturn() throws Exception {
        JobFlow.Job j = completed(14);
        UUID intent = claimed(j);
        send(confirm(j), 200);
        UUID key = UUID.randomUUID();
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, refund(intent, key)), Races.call(mvc, refund(intent, key)));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(returns(intent)).isEqualTo(1);
        assertThat(returnedTenge(intent)).isEqualTo(15000);
        assertThat(history(intent, "payment.return_requested")).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'finance.return_request' AND resource_id = :r")
                .param("r", intent.toString()).query(Long.class).single()).isEqualTo(1);
    }
}
