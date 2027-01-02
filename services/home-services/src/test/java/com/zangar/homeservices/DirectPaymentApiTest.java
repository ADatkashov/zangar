package com.zangar.homeservices;

import java.util.UUID;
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
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * Direct Payment Mode (ADR 019): client -> business -> specialist -> client -> business -> Control. The client's
 * statement never marks an order paid, commission is 0 whatever is configured, history cannot be rewritten.
 */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=direct", "zangar.payments.commission-bps=1000"})
class DirectPaymentApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode send(MockHttpServletRequestBuilder request, int expected) throws Exception {
        var response = mvc.perform(request).andExpect(status().is(expected)).andReturn().getResponse();
        String text = response.getContentAsString();
        return text.isEmpty() ? null : BookingApiTest.JSON.readTree(text);
    }

    private String cardPaymentState(JobFlow.Job j) throws Exception {
        JsonNode state = send(get("/api/v1/me/orders/" + j.id()).with(client(j)), 200).get("card").get("paymentState");
        return state.isNull() ? null : state.asString();
    }

    private static RequestPostProcessor client(JobFlow.Job j) { return BookingApiTest.as(j.client(), "consumer"); }

    private static RequestPostProcessor business(String subject) { return BookingApiTest.as(subject, "business"); }

    private static RequestPostProcessor pro(JobFlow.Job j) { return BookingApiTest.as(j.pro(), "pro"); }

    private RequestPostProcessor operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')")
                .param("s", s).param("r", role).update();
        return OperatorRbacTest.operator(s);
    }

    private static MockHttpServletRequestBuilder json(MockHttpServletRequestBuilder request, String body) {
        return request.contentType("application/json").content(body);
    }

    /** A completed, client-confirmed job with an approved 15000 estimate. */
    private JobFlow.Job completed(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        send(post("/api/v1/pro/jobs/" + j.id() + "/start").with(pro(j)), 200);
        send(json(post("/api/v1/pro/jobs/" + j.id() + "/estimates"),
                "{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}").with(pro(j)), 201);
        JsonNode est = send(get("/api/v1/me/orders/" + j.id() + "/documents/estimate").with(client(j)), 200);
        send(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + est.get("lines").get(0).get("id").asString() + "/approve")
                .with(client(j)), 200);
        send(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(pro(j)), 200);
        send(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion").with(client(j)), 200);
        return j;
    }

    private MockHttpServletRequestBuilder choose(JobFlow.Job j, String method) {
        return json(post("/api/v1/me/orders/" + j.id() + "/payment-intents"), "{\"method\":\"" + method + "\"}")
                .header("Idempotency-Key", "d-" + BookingApiTest.uid()).with(client(j));
    }

    private static String confirmation(int amount, String method) {
        return "{\"amountTenge\":" + amount + ",\"method\":\"" + method + "\"}";
    }

    private UUID offerOf(JobFlow.Job j) {
        return jdbc.sql("SELECT offer_id FROM booking_request WHERE id = :id").param("id", j.id()).query(UUID.class).single();
    }

    private UUID partnerOf(JobFlow.Job j) {
        return jdbc.sql("SELECT partner_id FROM booking_request WHERE id = :i").param("i", j.id()).query(UUID.class).single();
    }

    private UUID specialistOf(JobFlow.Job j) {
        return jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :i").param("i", j.id()).query(UUID.class).single();
    }

    private String member(UUID partner, String role) {
        String subject = role.toLowerCase() + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, :r)")
                .param("s", subject).param("p", partner).param("r", role).update();
        return subject;
    }

    @Test void directPaymentRunsThroughAllFourAppsWithZeroCommission() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job early = flow.jobAtArrived(41);
        flow.finish(early);
        send(choose(early, "cash"), 409);

        JobFlow.Job j = completed(42);
        JobFlow.Job other = completed(43);
        String order = "/api/v1/partner/orders/" + j.id() + "/payment";
        UUID partner = partnerOf(j);

        // Client: nothing configured means cash only; the business then publishes Kaspi QR with instructions.
        JsonNode config = send(get("/api/v1/me/payment-config").with(client(j)), 200);
        assertThat(config.get("mode").asString()).isEqualTo("direct");
        assertThat(config.get("savedMethodsSupported").asBoolean()).isFalse();
        JsonNode options = send(get("/api/v1/me/orders/" + j.id() + "/payment-options").with(client(j)), 200);
        assertThat(options.get("amountTenge").asInt()).isEqualTo(15000);
        assertThat(options.get("methods").size()).isEqualTo(1);
        assertThat(options.get("methods").get(0).get("kind").asString()).isEqualTo("cash");
        send(choose(j, "kaspi_qr"), 409);
        send(get("/api/v1/me/orders/" + j.id() + "/payment-options").with(client(other)), 404);

        String settings = """
                {"methods":[{"kind":"kaspi_qr","enabled":true,"instructions":"Kaspi QR на стойке мастера"},
                            {"kind":"cash","enabled":true}]}""";
        String manager = member(partner, "MANAGER");
        String staff = member(partner, "STAFF");
        send(json(put("/api/v1/partner/payment-settings"), settings).with(business(manager)), 403);
        send(json(put("/api/v1/partner/payment-settings"), settings).with(business(staff)), 403);
        JsonNode saved = send(json(put("/api/v1/partner/payment-settings"), settings).with(business(j.business())), 200);
        assertThat(saved.get("commissionBps").asInt()).isZero();
        send(json(put("/api/v1/partner/payment-settings"), "{\"methods\":[null]}").with(business(j.business())), 400);
        send(get("/api/v1/partner/payment-settings").with(business(staff)), 403);
        assertThat(send(get("/api/v1/partner/payment-settings").with(business(manager)), 200).get("canEdit").asBoolean()).isFalse();

        assertThat(cardPaymentState(j)).isNull();

        // Client chooses, changes the method and says they paid. The order is not paid.
        JsonNode intent = send(choose(j, "cash"), 201);
        String id = intent.get("id").asString();
        assertThat(intent.get("mode").asString()).isEqualTo("direct");
        assertThat(intent.get("provider").asString()).isEqualTo("direct");
        assertThat(intent.get("commissionTenge").asInt()).isZero();
        intent = send(choose(j, "kaspi_qr"), 200);
        assertThat(intent.get("id").asString()).isEqualTo(id);
        assertThat(intent.get("instructions").asString()).contains("Kaspi QR");
        send(post("/api/v1/me/payments/" + id + "/claim").with(client(other)), 404);
        for (int i = 0; i < 2; i++) {
            assertThat(send(post("/api/v1/me/payments/" + id + "/claim").with(client(j)), 200).get("status").asString())
                    .isEqualTo("processing");
        }
        assertThat(cardPaymentState(j)).isEqualTo("processing");
        send(post("/api/v1/me/payments/" + id + "/cancel").with(client(j)), 409);
        send(json(post("/api/v1/me/payments/" + id + "/confirm"), "{}").with(client(j)), 409);

        // Business: tenant isolation, role checks, rejection with a reason.
        send(get(order).with(business(other.business())), 404);
        send(json(post(order + "/confirm"), confirmation(15000, "kaspi_qr")).with(business(other.business())), 404);
        send(get(order).with(business(staff)), 403);
        send(json(post(order + "/confirm"), confirmation(15000, "kaspi_qr")).with(business(staff)), 403);
        send(json(post(order + "/confirm"), confirmation(15000, "kaspi_qr")).with(client(j)), 403);
        JsonNode rejected = send(json(post(order + "/reject"), "{\"reason\":\"Деньги не поступили\"}").with(business(manager)), 200);
        assertThat(rejected.get("payment").get("status").asString()).isEqualTo("created");
        assertThat(rejected.get("payment").get("rejectionReason").asString()).isEqualTo("Деньги не поступили");
        send(post("/api/v1/me/payments/" + id + "/claim").with(client(j)), 200);

        assertThat(send(get("/api/v1/pro/jobs").with(pro(j)), 200).get(0).get("paidTenge").isNull()).isTrue();
        // Specialist: no right until the owner grants it.
        JsonNode job = send(get("/api/v1/pro/jobs/" + j.id() + "/payment").with(pro(j)), 200);
        assertThat(job.get("canConfirm").asBoolean()).isFalse();
        send(json(post("/api/v1/pro/jobs/" + j.id() + "/payment/confirm"), confirmation(15000, "kaspi_qr")).with(pro(j)), 403);
        send(get("/api/v1/pro/jobs/" + j.id() + "/payment").with(pro(other)), 404);
        String collector = "/api/v1/partner/payment-settings/collectors/" + specialistOf(j);
        send(json(put(collector), "{\"canConfirm\":true}").with(business(manager)), 403);
        send(json(put(collector), "{\"canConfirm\":true}").with(business(other.business())), 404);
        send(json(put(collector), "{\"canConfirm\":true}").with(business(j.business())), 200);
        send(json(post("/api/v1/pro/jobs/" + j.id() + "/payment/confirm"), confirmation(14000, "kaspi_qr")).with(pro(j)), 409);
        for (int i = 0; i < 2; i++) {
            JsonNode paid = send(json(post("/api/v1/pro/jobs/" + j.id() + "/payment/confirm"), confirmation(15000, "kaspi_qr"))
                    .with(pro(j)), 200);
            assertThat(paid.get("payment").get("status").asString()).isEqualTo("succeeded");
            assertThat(paid.get("payment").get("confirmedByRole").asString()).isEqualTo("specialist");
        }
        JsonNode proJob = send(get("/api/v1/pro/jobs").with(pro(j)), 200).get(0);
        assertThat(proJob.get("agreedAmountTenge").asInt()).isEqualTo(15000);
        assertThat(proJob.get("paidTenge").asInt()).isEqualTo(15000);
        assertThat(proJob.get("paidAt").isNull()).isFalse();
        assertThat(cardPaymentState(j)).isEqualTo("succeeded");
        send(choose(j, "cash"), 409);
        send(json(post(order + "/reject"), "{\"reason\":\"Поздно\"}").with(business(j.business())), 409);

        // No commission, no debt, no settlement legs.
        assertThat(jdbc.sql("SELECT commission_tenge + commission_bps FROM payment_intent WHERE id = :i")
                .param("i", UUID.fromString(id)).query(Integer.class).single()).isZero();
        assertThat(jdbc.sql("SELECT count(*) FROM payment_settlement WHERE intent_id = :i").param("i", UUID.fromString(id))
                .query(Long.class).single()).isZero();
        JsonNode page = send(get("/api/v1/partner/payments").with(business(j.business())), 200);
        assertThat(page.get("receivedTenge").asInt()).isEqualTo(15000);
        assertThat(page.get("commissionTenge").asInt()).isZero();
        assertThat(send(get("/api/v1/partner/payments").with(business(other.business())), 200).get("total").asInt()).isZero();

        // History cannot be rewritten, even by SQL.
        assertThatThrownBy(() -> jdbc.sql("UPDATE payment_intent SET amount_tenge = 1 WHERE id = :i")
                .param("i", UUID.fromString(id)).update()).hasMessageContaining("payment");
        assertThatThrownBy(() -> jdbc.sql("UPDATE payment_intent SET status = 'created' WHERE id = :i")
                .param("i", UUID.fromString(id)).update()).hasMessageContaining("payment");
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM payment_event WHERE intent_id = :i")
                .param("i", UUID.fromString(id)).update()).hasMessageContaining("payment");

        // Control: monitoring, filters, mode, reconciliation; the return is a request, not a money movement.
        var finance = operator("finance");
        String number = jdbc.sql("SELECT order_number FROM booking_request WHERE id = :i").param("i", j.id()).query(String.class).single();
        JsonNode list = send(get("/api/v1/control/finance/payments").with(finance).param("q", number)
                .param("mode", "direct").param("method", "kaspi_qr"), 200);
        assertThat(list.get("total").asInt()).isEqualTo(1);
        assertThat(list.get("items").get(0).get("confirmedByRole").asString()).isEqualTo("specialist");
        assertThat(list.get("summary").get("commissionTenge").asInt()).isZero();
        JsonNode mode = send(get("/api/v1/control/finance/payment-mode").with(finance), 200);
        assertThat(mode.get("mode").asString()).isEqualTo("direct");
        assertThat(mode.get("commissionBps").asInt()).isZero();
        assertThat(mode.get("onlineReady").asBoolean()).isFalse();
        assertThat(send(get("/api/v1/control/finance/reconciliation").with(finance), 200).get("received").get("bySpecialist").asInt())
                .isGreaterThanOrEqualTo(1);
        send(get("/api/v1/control/finance/reconciliation").with(operator("support")), 403);

        String refund = "/api/v1/control/finance/payments/" + id + "/refund";
        String key = UUID.randomUUID().toString();
        String ask = "{\"amountTenge\":4000,\"reason\":\"Скидка за задержку\"}";
        send(json(post(refund), ask).header("Idempotency-Key", key).with(operator("analyst")), 403);
        for (int i = 0; i < 2; i++) {
            JsonNode detail = send(json(post(refund), ask).header("Idempotency-Key", key).with(finance), 200);
            assertThat(detail.get("payment").get("refundedTenge").asInt()).isZero();
            assertThat(detail.get("returns").size()).isEqualTo(1);
            assertThat(detail.get("returns").get(0).get("state").asString()).isEqualTo("requested");
        }
        send(json(post(refund), "{\"amountTenge\":12000,\"reason\":\"Слишком много\"}")
                .header("Idempotency-Key", UUID.randomUUID().toString()).with(finance), 409);
        String returnId = send(get("/api/v1/control/finance/payment-returns").with(finance).param("state", "requested")
                .param("limit", "100"), 200).get("items").valueStream()
                .filter(r -> r.get("intentId").asString().equals(id)).findFirst().orElseThrow().get("id").asString();
        var listed = send(get("/api/v1/control/finance/payment-returns").with(finance).param("state", "requested")
                .param("limit", "100").param("from", java.time.OffsetDateTime.now().minusHours(1).toString()), 200);
        var mineListed = listed.get("items").valueStream().filter(r -> r.get("id").asString().equals(returnId)).findFirst().orElseThrow();
        assertThat(mineListed.get("partnerName").asString()).isNotBlank();
        assertThat(mineListed.get("serviceTitle").asString()).isNotBlank();
        assertThat(listed.get("totalAmountTenge").asLong()).isGreaterThanOrEqualTo(mineListed.get("amountTenge").asLong());
        var later = send(get("/api/v1/control/finance/payment-returns").with(finance)
                .param("from", java.time.OffsetDateTime.now().plusDays(1).toString()), 200);
        assertThat(later.get("total").asLong()).isZero();
        assertThat(later.get("totalAmountTenge").asLong()).isZero();

        // Business sends, client says it did not arrive, business sends again, client confirms.
        String sendUrl = "/api/v1/partner/payment-returns/" + returnId + "/send";
        String mine = "/api/v1/me/payments/" + id + "/returns/" + returnId;
        send(post(mine + "/confirm").with(client(j)), 409);
        send(json(post(sendUrl), "{\"method\":\"remote\"}").with(business(other.business())), 404);
        send(json(post(sendUrl), "{\"method\":\"remote\"}").with(business(manager)), 200);
        send(post(mine + "/confirm").with(client(other)), 404);
        send(json(post(mine + "/reject"), "{\"reason\":\"Не пришли\"}").with(client(j)), 200);
        send(json(post(sendUrl), "{\"method\":\"cash\"}").with(business(manager)), 200);
        for (int i = 0; i < 2; i++) {
            JsonNode detail = send(post(mine + "/confirm").with(client(j)), 200);
            assertThat(detail.get("payment").get("refundedTenge").asInt()).isEqualTo(4000);
            assertThat(detail.get("payment").get("status").asString()).isEqualTo("partially_refunded");
        }
        assertThat(send(get("/api/v1/partner/payments").with(business(j.business())), 200).get("returnedTenge").asInt()).isEqualTo(4000);

        // A return the business starts itself is idempotent by key and limited by what is left.
        String own = "/api/v1/partner/payments/" + id + "/returns";
        String ownKey = UUID.randomUUID().toString();
        String body = "{\"amountTenge\":11000,\"reason\":\"Отмена работ\",\"method\":\"cash\"}";
        send(json(post(own), body).header("Idempotency-Key", ownKey).with(business(staff)), 403);
        String first = send(json(post(own), body).header("Idempotency-Key", ownKey).with(business(j.business())), 200).get("id").asString();
        assertThat(send(json(post(own), body).header("Idempotency-Key", ownKey).with(business(j.business())), 200).get("id").asString())
                .isEqualTo(first);
        send(json(post(own), "{\"amountTenge\":1,\"reason\":\"Лишнее\",\"method\":\"cash\"}")
                .header("Idempotency-Key", UUID.randomUUID().toString()).with(business(j.business())), 409);

        JsonNode history = send(get("/api/v1/me/payments/" + id).with(client(j)), 200).get("history");
        assertThat(history.valueStream().map(e -> e.get("type").asString()).toList()).contains("payment.created",
                "payment.method_changed", "payment.claimed", "payment.rejected", "payment.confirmed", "payment.return_requested",
                "payment.return_sent", "payment.return_rejected", "payment.return_confirmed");

        for (String kind : new String[] {"payments", "refunds"}) {
            mvc.perform(get("/api/v1/control/finance/export").with(finance).param("kind", kind)).andExpect(status().isOk());
        }
    }

    @Test void cashIsConfirmedWithoutAClaimAndNobodyConfirmsTheirOwnOrder() throws Exception {
        JobFlow.Job j = completed(44);
        send(choose(j, "cash"), 201);
        String id = send(get("/api/v1/me/orders/" + j.id() + "/payment").with(client(j)), 200).get("id").asString();
        assertThat(send(post("/api/v1/me/payments/" + id + "/cancel").with(client(j)), 200).get("status").asString())
                .isEqualTo("cancelled");

        // The client is also a manager of the company that did the work: still not allowed.
        UUID partner = partnerOf(j);
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, :p, 'MANAGER')")
                .param("s", j.client()).param("p", partner).update();
        mvc.perform(json(post("/api/v1/partner/orders/" + j.id() + "/payment/confirm"), confirmation(15000, "cash"))
                        .with(business(j.client())))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("self_confirmation"));

        JsonNode paid = send(json(post("/api/v1/partner/orders/" + j.id() + "/payment/confirm"), confirmation(15000, "cash"))
                .with(business(j.business())), 200);
        assertThat(paid.get("payment").get("status").asString()).isEqualTo("succeeded");
        assertThat(paid.get("payment").get("confirmedByRole").asString()).isEqualTo("business");
        var day = java.time.LocalDate.now(java.time.ZoneId.of("Asia/Almaty"));
        assertThat(send(get("/api/v1/partner/team-stats?from=" + day.minusDays(1) + "&to=" + day).with(business(j.business())), 200)
                .get("revenueTenge").asInt()).isEqualTo(15000);
        assertThat(send(get("/api/v1/partner/services/" + offerOf(j) + "/analytics").with(business(j.business())), 200)
                .get("revenueTenge").asInt()).isEqualTo(15000);
        mvc.perform(post("/api/v1/me/payment-methods").with(client(j)).contentType("application/json")
                        .content("{\"brand\":\"visa\",\"last4\":\"4242\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("payment_mode_direct"));
    }

    @Test void disputeDecisionOnADirectPaymentAsksForAReturnInsteadOfMovingMoney() throws Exception {
        JobFlow.Job j = completed(45);
        send(json(post("/api/v1/partner/orders/" + j.id() + "/payment/confirm"), confirmation(15000, "cash"))
                .with(business(j.business())), 200);
        String dispute = send(json(post("/api/v1/booking-requests/" + j.id() + "/disputes"),
                "{\"reason\":\"quality\",\"description\":\"Розетка не работает\"}").with(client(j)), 201).get("id").asString();
        var support = operator("support");
        String url = "/api/v1/control/dispute-cases/" + dispute + "/decision";
        String key = UUID.randomUUID().toString();
        String decision = "{\"outcome\":\"resolved\",\"resolution\":\"Вернуть часть оплаты\",\"refundTenge\":6000}";
        for (int i = 0; i < 2; i++) {
            JsonNode out = send(json(post(url), decision).header("Idempotency-Key", key).with(support), 200);
            assertThat(out.get("refundedTenge").asInt()).isZero();
            assertThat(out.get("returnRequestedTenge").asInt()).isEqualTo(6000);
            assertThat(out.get("dispute").get("payment").get("refundableTenge").asInt()).isEqualTo(9000);
        }
        assertThat(jdbc.sql("SELECT count(*) FROM payment_return r JOIN payment_intent p ON p.id = r.intent_id WHERE p.order_id = :o")
                .param("o", j.id()).query(Long.class).single()).isEqualTo(1);
    }
}
