package com.zangar.homeservices;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.HexFormat;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Signed PSP webhooks (normalized shape): HMAC required, amounts verified against the intent,
 *  a replayed eventId is a no-op, refunds arriving by webhook claw back the partner leg. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.webhook-secret=test-webhook-secret"})
class PaymentsWebhookTest extends IntegrationBase {
    private static final String SECRET = "test-webhook-secret";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    private JsonNode body(MvcResult r) throws Exception {
        return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString());
    }

    private static String sign(String secret, String rawBody) throws Exception {
        String t = Long.toString(Instant.now().getEpochSecond());
        Mac mac = Mac.getInstance("HmacSHA256");
        mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
        String v1 = HexFormat.of().formatHex(mac.doFinal((t + "." + rawBody).getBytes(StandardCharsets.UTF_8)));
        return "t=" + t + ",v1=" + v1;
    }

    private JobFlow.Job completedConfirmed(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/start")
                .with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates")
                .with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}"))
                .andExpect(status().isCreated());
        JsonNode est = body(mvc.perform(get("/api/v1/me/orders/" + j.id() + "/documents/estimate")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk()).andReturn());
        String estimateId = est.get("lines").get(0).get("id").asString();
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + estimateId + "/approve")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/complete")
                .with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        return j;
    }

    private JsonNode createIntent(JobFlow.Job j, String key) throws Exception {
        return body(mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents")
                        .with(BookingApiTest.as(j.client(), "consumer")).header("Idempotency-Key", key))
                .andExpect(status().isCreated()).andReturn());
    }

    private MvcResult webhook(String rawBody, String secret) throws Exception {
        return mvc.perform(post("/api/v1/payments/webhooks/mock").contentType("application/json")
                        .header("X-Zangar-Signature", sign(secret, rawBody)).content(rawBody))
                .andReturn();
    }

    @Test void signedSuccessSettlesOnceAndReplayIsNoOp() throws Exception {
        JobFlow.Job j = completedConfirmed(42);
        JsonNode intent = createIntent(j, "wh-1");
        String intentId = intent.get("id").asString();
        mvc.perform(post("/api/v1/me/payments/" + intentId + "/confirm")
                        .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                        .content("{\"scenario\":\"pending\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("processing"));

        String raw = "{\"eventId\":\"evt-wh-1-" + intentId + "\",\"type\":\"payment.succeeded\",\"providerRef\":\"mock_" + intentId
                + "\",\"amountTenge\":15000,\"commissionTenge\":0}";
        JsonNode applied = body(webhook(raw, SECRET));
        // The webhook call itself has no JWT: the signature authenticated it.
        assertThat(applied.get("status").asString()).isEqualTo("succeeded");

        JsonNode replay = body(webhook(raw, SECRET));
        assertThat(replay.get("status").asString()).isEqualTo("succeeded");
        JsonNode settlement = body(mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(settlement.get("entries").size()).isEqualTo(1);
        assertThat(settlement.get("partnerPayableTenge").asInt()).isEqualTo(15000);
    }

    @Test void badSignatureAmountMismatchAndUnknownRefAreRejected() throws Exception {
        JobFlow.Job j = completedConfirmed(43);
        JsonNode intent = createIntent(j, "wh-2");
        String intentId = intent.get("id").asString();
        String raw = "{\"eventId\":\"evt-wh-2\",\"type\":\"payment.succeeded\",\"providerRef\":\"mock_" + intentId
                + "\",\"amountTenge\":15000}";

        mvc.perform(post("/api/v1/payments/webhooks/mock").contentType("application/json")
                        .header("X-Zangar-Signature", sign("wrong-secret", raw)).content(raw))
                .andExpect(status().isUnauthorized()).andExpect(jsonPath("$.code").value("invalid_signature"));
        mvc.perform(post("/api/v1/payments/webhooks/mock").contentType("application/json").content(raw))
                .andExpect(status().isUnauthorized());

        String wrongAmount = "{\"eventId\":\"evt-wh-3\",\"type\":\"payment.succeeded\",\"providerRef\":\"mock_" + intentId
                + "\",\"amountTenge\":1}";
        mvc.perform(post("/api/v1/payments/webhooks/mock").contentType("application/json")
                        .header("X-Zangar-Signature", sign(SECRET, wrongAmount)).content(wrongAmount))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));

        String missing = wrongAmount.replace(",\"amountTenge\":1", "");
        mvc.perform(post("/api/v1/payments/webhooks/mock").contentType("application/json")
                        .header("X-Zangar-Signature", sign(SECRET, missing)).content(missing))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));

        String unknown = "{\"eventId\":\"evt-wh-4\",\"type\":\"payment.succeeded\",\"providerRef\":\"mock_does-not-exist\",\"amountTenge\":15000}";
        mvc.perform(post("/api/v1/payments/webhooks/mock").contentType("application/json")
                        .header("X-Zangar-Signature", sign(SECRET, unknown)).content(unknown))
                .andExpect(status().isNotFound());
    }

    @Test void webhookRefundClawsBackOnce() throws Exception {
        JobFlow.Job j = completedConfirmed(44);
        JsonNode intent = createIntent(j, "wh-3");
        String intentId = intent.get("id").asString();
        mvc.perform(post("/api/v1/me/payments/" + intentId + "/confirm")
                        .with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("succeeded"));

        String partner = body(mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn())
                .get("entries").get(0).get("partnerId").asString();
        String transfer = """
                {"eventId":"paid-%s","type":"settlement.transferred","providerRef":"mock_%s",
                 "partnerId":"%s","operationRef":"allocation-%s","amountTenge":12000}
                """.formatted(intentId,intentId,partner,intentId);
        webhook(transfer, SECRET);
        webhook(transfer.replace("paid-", "repeated-"), SECRET);
        webhook(transfer.replace("paid-", "fee-").replace("settlement.transferred","settlement.acquiring")
                .replace("12000}", "100}"), SECRET);
        var day = java.time.LocalDate.now(java.time.ZoneId.of("Asia/Almaty"));
        String report = "/api/v1/partner/finance/report?from=" + day.minusDays(1) + "&to=" + day;
        mvc.perform(get(report).with(BookingApiTest.as(j.business(),"business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.outstandingTenge").value(3000))
                .andExpect(jsonPath("$.orders[0].transferredTenge").value(12000))
                .andExpect(jsonPath("$.orders[0].acquiringTenge").value(100))
                .andExpect(jsonPath("$.transferredTenge").doesNotExist());

        String raw = "{\"eventId\":\"evt-wh-5-" + intentId + "\",\"type\":\"payment.refunded\",\"providerRef\":\"mock_" + intentId
                + "\",\"amountTenge\":4000}";
        try (var pool = java.util.concurrent.Executors.newFixedThreadPool(2)) {
            var start = new java.util.concurrent.CyclicBarrier(2);
            java.util.concurrent.Callable<Integer> replay = () -> {
                start.await(10, java.util.concurrent.TimeUnit.SECONDS);
                return body(webhook(raw, SECRET)).get("refundedTenge").asInt();
            };
            var first = pool.submit(replay);
            var second = pool.submit(replay);
            assertThat(first.get()).isEqualTo(4000);
            assertThat(second.get()).isEqualTo(4000);
        }
        JsonNode refunded = body(webhook(raw, SECRET));
        assertThat(refunded.get("status").asString()).isEqualTo("partially_refunded");
        assertThat(refunded.get("refundedTenge").asInt()).isEqualTo(4000);

        JsonNode replay = body(webhook(raw, SECRET));
        assertThat(replay.get("refundedTenge").asInt()).isEqualTo(4000);
        JsonNode settlement = body(mvc.perform(get("/api/v1/control/payments/" + intentId + "/settlement")
                        .with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        assertThat(settlement.get("partnerPayableTenge").asInt()).isEqualTo(11000);
        mvc.perform(get(report).with(BookingApiTest.as(j.business(),"business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.debtTenge").value(1000))
                .andExpect(jsonPath("$.outstandingTenge").value(0));
        String chargeback = raw.replace("evt-wh-5-", "chargeback-").replace("payment.refunded","payment.chargeback")
                .replace("4000}", "11000}");
        assertThat(body(webhook(chargeback, SECRET)).get("status").asString()).isEqualTo("refunded");
        assertThat(body(webhook(chargeback, SECRET)).get("refundedTenge").asInt()).isEqualTo(15000);
        mvc.perform(get(report).with(BookingApiTest.as(j.business(),"business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.debtTenge").value(12000))
                .andExpect(jsonPath("$.discrepancies").value(0));
    }

    @Test void oversizedBodyIsRefusedBeforeTheSignatureCheck() throws Exception {
        mvc.perform(post("/api/v1/payments/webhooks/mock").contentType("application/json").content("x".repeat(64 * 1024 + 1)))
                .andExpect(status().is(413)).andExpect(jsonPath("$.code").value("payload_too_large"));
    }
}
