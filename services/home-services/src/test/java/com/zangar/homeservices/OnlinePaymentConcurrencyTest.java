package com.zangar.homeservices;

import com.zangar.homeservices.Races.Reply;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HexFormat;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.Callable;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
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
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Online (mock provider) payments under concurrency: duplicate webhooks and competing refunds move money once. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock",
        "zangar.payments.commission-bps=1000", "zangar.payments.webhook-secret=race-secret"})
class OnlinePaymentConcurrencyTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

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

    private MockHttpServletRequestBuilder createIntent(JobFlow.Job j, String key) {
        return post("/api/v1/me/orders/" + j.id() + "/payment-intents").header("Idempotency-Key", key)
                .with(BookingApiTest.as(j.client(), "consumer"));
    }

    private UUID intent(JobFlow.Job j) throws Exception {
        return UUID.fromString(send(createIntent(j, "o-" + BookingApiTest.uid()), 201).get("id").asString());
    }

    private static MockHttpServletRequestBuilder webhook(String raw) throws Exception {
        String t = Long.toString(Instant.now().getEpochSecond());
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec("race-secret".getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
        String v1 = HexFormat.of().formatHex(mac.doFinal((t + "." + raw).getBytes(StandardCharsets.UTF_8)));
        return json(post("/api/v1/payments/webhooks/mock"), raw).header("X-Zangar-Signature", "t=" + t + ",v1=" + v1);
    }

    private static String succeeded(UUID intent, String eventId) {
        return "{\"eventId\":\"" + eventId + "\",\"type\":\"payment.succeeded\",\"providerRef\":\"mock_" + intent + "\",\"amountTenge\":15000}";
    }

    private long providerEvents(UUID intent) {
        return jdbc.sql("SELECT count(*) FROM payment_event WHERE intent_id = :i AND provider_event_id IS NOT NULL")
                .param("i", intent).query(Long.class).single();
    }

    private String paymentStatus(UUID intent) {
        return jdbc.sql("SELECT status FROM payment_intent WHERE id = :i").param("i", intent).query(String.class).single();
    }

    private int refunded(UUID intent) {
        return jdbc.sql("SELECT refunded_tenge FROM payment_intent WHERE id = :i").param("i", intent).query(Integer.class).single();
    }

    /** kind -> "count:sum" of the settlement legs. */
    private String leg(UUID intent, String kind) {
        return jdbc.sql("SELECT count(*) || ':' || coalesce(sum(amount_tenge), 0) FROM payment_settlement WHERE intent_id = :i AND kind = :k")
                .param("i", intent).param("k", kind).query(String.class).single();
    }

    private static List<Integer> codes(List<Reply> replies) {
        return replies.stream().map(Reply::status).toList();
    }

    @Test void parallelDeliveriesOfOneSuccessEventSettleOnce() throws Exception {
        UUID intent = intent(completed(2));
        String raw = succeeded(intent, "race-evt-" + intent);
        List<Callable<Reply>> calls = new ArrayList<>();
        for (int i = 0; i < 6; i++) calls.add(Races.call(mvc, webhook(raw)));
        assertThat(codes(Races.parallel(calls))).containsOnly(200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(providerEvents(intent)).isEqualTo(1);
        assertThat(leg(intent, "partner_payable")).isEqualTo("1:13500");
        assertThat(leg(intent, "platform_commission")).isEqualTo("1:1500");
    }

    @Test void twoDifferentSuccessEventsInParallelStillSettleOnce() throws Exception {
        UUID intent = intent(completed(3));
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, webhook(succeeded(intent, "race-a-" + intent))),
                Races.call(mvc, webhook(succeeded(intent, "race-b-" + intent))));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertThat(paymentStatus(intent)).isEqualTo("succeeded");
        assertThat(providerEvents(intent)).isEqualTo(2);
        assertThat(leg(intent, "partner_payable")).isEqualTo("1:13500");
        assertThat(leg(intent, "platform_commission")).isEqualTo("1:1500");
    }

    @Test void parallelIntentCreationWithOneKeyOpensOneIntent() throws Exception {
        JobFlow.Job j = completed(4);
        String key = "o-" + BookingApiTest.uid();
        List<Callable<Reply>> calls = new ArrayList<>();
        for (int i = 0; i < 6; i++) calls.add(Races.call(mvc, createIntent(j, key)));
        var replies = Races.parallel(calls);
        assertThat(codes(replies)).containsOnly(200, 201).containsOnlyOnce(201);
        assertThat(replies).extracting(r -> BookingApiTest.JSON.readTree(r.body()).get("id").asString()).containsOnly(
                jdbc.sql("SELECT id::text FROM payment_intent WHERE order_id = :o").param("o", j.id()).query(String.class).single());
    }

    private UUID paid(JobFlow.Job j) throws Exception {
        UUID intent = intent(j);
        send(webhook(succeeded(intent, "race-paid-" + intent)), 200);
        return intent;
    }

    private String dispute(JobFlow.Job j) throws Exception {
        return send(json(post("/api/v1/booking-requests/" + j.id() + "/disputes"), "{\"reason\":\"quality\",\"description\":\"Течёт снова\"}")
                .with(BookingApiTest.as(j.client(), "consumer")), 201).get("id").asString();
    }

    private MockHttpServletRequestBuilder refund(UUID intent, UUID key) {
        return json(post("/api/v1/control/finance/payments/" + intent + "/refund"), "{\"amountTenge\":15000,\"reason\":\"Возврат клиенту\"}")
                .header("Idempotency-Key", key.toString()).with(BookingApiTest.control());
    }

    private MockHttpServletRequestBuilder decide(String dispute) {
        return json(post("/api/v1/control/dispute-cases/" + dispute + "/decision"),
                "{\"outcome\":\"resolved\",\"resolution\":\"Вернуть всю сумму\",\"refundTenge\":15000}")
                .header("Idempotency-Key", UUID.randomUUID().toString()).with(BookingApiTest.control());
    }

    private void assertRefundedExactlyOnce(UUID intent) {
        assertThat(paymentStatus(intent)).isEqualTo("refunded");
        assertThat(refunded(intent)).isEqualTo(15000);
        assertThat(jdbc.sql("SELECT count(*) FROM payment_event WHERE intent_id = :i AND type = 'payment.refunded'")
                .param("i", intent).query(Long.class).single()).isEqualTo(1);
        assertThat(leg(intent, "partner_clawback")).isEqualTo("1:13500");
        assertThat(leg(intent, "commission_reversal")).isEqualTo("1:1500");
    }

    @Test void disputeDecisionQueuedBeforeAControlRefundRefundsOnce() throws Exception {
        JobFlow.Job j = completed(5);
        UUID intent = paid(j);
        String dispute = dispute(j);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, decide(dispute)), Races.call(mvc, refund(intent, UUID.randomUUID())));
        assertThat(codes(replies)).containsExactly(200, 409);
        assertRefundedExactlyOnce(intent);
    }

    @Test void controlRefundQueuedBeforeADisputeDecisionLeavesTheDisputeOpen() throws Exception {
        JobFlow.Job j = completed(6);
        UUID intent = paid(j);
        String dispute = dispute(j);
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, refund(intent, UUID.randomUUID())), Races.call(mvc, decide(dispute)));
        assertThat(codes(replies)).containsExactly(200, 422);
        assertThat(jdbc.sql("SELECT status FROM dispute WHERE id = :i").param("i", UUID.fromString(dispute)).query(String.class).single())
                .isEqualTo("open");
        assertRefundedExactlyOnce(intent);
    }

    @Test void parallelRetriesOfOneControlRefundRefundOnce() throws Exception {
        JobFlow.Job j = completed(7);
        UUID intent = paid(j);
        UUID key = UUID.randomUUID();
        var replies = Races.queued(LOCK_INTENT, intent, Races.call(mvc, refund(intent, key)), Races.call(mvc, refund(intent, key)));
        assertThat(codes(replies)).containsExactly(200, 200);
        assertRefundedExactlyOnce(intent);
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'finance.refund' AND resource_id = :r")
                .param("r", intent.toString()).query(Long.class).single()).isEqualTo(1);
    }
}
