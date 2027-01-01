package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.sql.DriverManager;
import java.util.UUID;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;

/** An order stuck in progress: the customer or the company disputes it and an operator completes or cancels it. */
@SpringBootTest
@AutoConfigureMockMvc
class UnfinishedOrderDisputeApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private record Order(String business, String pro, String client, String id) {}

    private JsonNode send(MockHttpServletRequestBuilder request, String subject, String role, String json, int expected) throws Exception {
        var who = "control".equals(role) ? BookingApiTest.control() : BookingApiTest.as(subject, role);
        if (json != null) request.contentType("application/json").content(json);
        var out = mvc.perform(request.with(who)).andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
        return out.isEmpty() ? null : BookingApiTest.JSON.readTree(out);
    }

    /** A real order in progress whose only proposed amount the customer rejected. */
    private Order stuck(int day) throws Exception {
        String biz = "biz-" + BookingApiTest.uid(), pro = "pro-" + BookingApiTest.uid(), client = "c-" + BookingApiTest.uid();
        String partner = send(post("/api/v1/control/partners"), "ctl", "control",
                "{\"name\":\"D " + biz + "\",\"memberSubject\":\"" + biz + "\"}", 201).get("id").asString();
        String spec = send(post("/api/v1/control/partners/" + partner + "/specialists"), "ctl", "control",
                "{\"name\":\"М " + pro + "\",\"memberSubject\":\"" + pro + "\"}", 201).get("id").asString();
        String offer = send(post("/api/v1/partner/services"), biz, "business", """
                {"city":"almaty","title":"Электрик","summary":"Электрик на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":8000,"masterName":"Ерлан",
                 "included":["Диагностика"],"workStart":"09:00","workEnd":"13:00","slotMinutes":60}""", 201).get("id").asString();
        String id = send(post("/api/v1/booking-requests").header("Idempotency-Key", "k-" + BookingApiTest.uid()), client, "consumer", """
                {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","note":"x"}""".formatted(offer, BookingApiTest.slot(day, 10)), 201)
                .get("id").asString();
        send(post("/api/v1/partner/booking-requests/" + id + "/confirm"), biz, "business", null, 200);
        send(post("/api/v1/partner/booking-requests/" + id + "/assign"), biz, "business", "{\"specialistId\":\"" + spec + "\"}", 200);
        for (String a : new String[] {"accept", "depart", "arrive"}) send(post("/api/v1/pro/jobs/" + id + "/" + a), pro, "pro", null, 200);
        String estimate = send(post("/api/v1/pro/jobs/" + id + "/estimates"), pro, "pro",
                "{\"kind\":\"estimate\",\"title\":\"Работа\",\"amountTenge\":20000}", 201).get("id").asString();
        send(post("/api/v1/pro/jobs/" + id + "/start"), pro, "pro", null, 200);
        send(post("/api/v1/booking-requests/" + id + "/estimates/" + estimate + "/reject"), client, "consumer", null, 200);
        return new Order(biz, pro, client, id);
    }

    private static final String DISPUTE = "{\"reason\":\"price\",\"description\":\"Не согласны о сумме\"}";

    private JsonNode decide(String dispute, String extra, int expected) throws Exception {
        return decide("ctl", dispute, extra, expected);
    }

    private JsonNode decide(String operator, String dispute, String extra, int expected) throws Exception {
        var request = post("/api/v1/control/dispute-cases/" + dispute + "/decision").header("Idempotency-Key", UUID.randomUUID().toString());
        var who = "ctl".equals(operator) ? BookingApiTest.control() : OperatorRbacTest.operator(operator);
        var out = mvc.perform(request.with(who).contentType("application/json").content("{\"outcome\":\"resolved\",\"resolution\":\"Решение оператора\"" + extra + "}"))
                .andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
        return BookingApiTest.JSON.readTree(out);
    }

    private String orderStatus(Order o) throws Exception {
        return send(get("/api/v1/booking-requests/" + o.id()), o.client(), "consumer", null, 200).get("status").asString();
    }

    @Test void theOperatorCompletesTheOrderForTheAmountTheySet() throws Exception {
        Order o = stuck(3);
        var opened = send(post("/api/v1/booking-requests/" + o.id() + "/disputes"), o.client(), "consumer", DISPUTE, 201);
        String dispute = opened.get("id").asString();
        assertThat(opened.get("openedBy").asString()).isEqualTo("consumer");

        // upholding it has to say what happens to the order, by either Control endpoint
        assertThat(decide(dispute, "", 422).get("code").asString()).isEqualTo("order_action_required");
        send(post("/api/v1/control/disputes/" + dispute + "/resolve"), "ctl", "control",
                "{\"outcome\":\"resolved\",\"resolution\":\"Решение\"}", 422);
        decide(dispute, ",\"orderAction\":\"complete\"", 422);
        decide(dispute, ",\"orderAction\":\"cancel\",\"amountTenge\":100", 422);
        assertThat(orderStatus(o)).isEqualTo("in_progress");

        decide(dispute, ",\"orderAction\":\"complete\",\"amountTenge\":15000", 200);
        assertThat(orderStatus(o)).isEqualTo("completed");
        var estimates = send(get("/api/v1/booking-requests/" + o.id() + "/estimates"), o.client(), "consumer", null, 200);
        assertThat(estimates.get(estimates.size() - 1).get("status").asString()).isEqualTo("approved");
        assertThat(estimates.get(estimates.size() - 1).get("amountTenge").asInt()).isEqualTo(15000);
        var jobs = send(get("/api/v1/pro/jobs"), o.pro(), "pro", null, 200).toString();
        assertThat(jobs).contains("\"agreedAmountTenge\":15000");
        var events = send(get("/api/v1/control/booking-requests/" + o.id() + "/events"), "ctl", "control", null, 200).toString();
        assertThat(events).contains("dispute_resolved", "operator 15000");
    }

    /** Support decides disputes but has no finance right: it may only close for what the customer agreed to. */
    @Test void withoutTheFinanceRightOnlyTheAgreedAmountCompletesTheOrder() throws Exception {
        String support = "support-" + UUID.randomUUID();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Op', 'support', 'test')")
                .param("s", support).update();
        Order unpriced = stuck(9), agreed = stuck(10);
        String complete = ",\"orderAction\":\"complete\",\"amountTenge\":";

        String dispute = send(post("/api/v1/booking-requests/" + unpriced.id() + "/disputes"), unpriced.client(), "consumer", DISPUTE, 201)
                .get("id").asString();
        assertThat(decide(support, dispute, complete + "20000", 403).get("code").asString()).isEqualTo("amount_needs_finance");
        assertThat(orderStatus(unpriced)).isEqualTo("in_progress");
        decide(support, dispute, ",\"orderAction\":\"cancel\"", 200); // nothing was decided by the refused attempt

        String estimate = send(post("/api/v1/pro/jobs/" + agreed.id() + "/estimates"), agreed.pro(), "pro",
                "{\"kind\":\"estimate\",\"title\":\"Работа\",\"amountTenge\":18000}", 201).get("id").asString();
        send(post("/api/v1/booking-requests/" + agreed.id() + "/estimates/" + estimate + "/approve"), agreed.client(), "consumer", null, 200);
        dispute = send(post("/api/v1/booking-requests/" + agreed.id() + "/disputes"), agreed.client(), "consumer", DISPUTE, 201)
                .get("id").asString();
        decide(support, dispute, complete + "18001", 403);
        decide(support, dispute, complete + "18000", 200);
        assertThat(orderStatus(agreed)).isEqualTo("completed");
    }

    @Test void theCompanyDisputesAndTheOperatorCancels() throws Exception {
        Order o = stuck(4), other = stuck(5);
        String url = "/api/v1/partner/booking-requests/" + o.id() + "/disputes";
        send(post(url), other.business(), "business", DISPUTE, 404);
        String dispute = send(post(url), o.business(), "business", DISPUTE, 201).get("id").asString();
        assertThat(send(post(url), o.business(), "business", DISPUTE, 409).get("code").asString()).isEqualTo("dispute_open");
        // the customer sees it, answers in it, but cannot withdraw the company's dispute
        var seen = send(get("/api/v1/booking-requests/" + o.id() + "/disputes"), o.client(), "consumer", null, 200);
        assertThat(seen.get(0).get("openedBy").asString()).isEqualTo("business");
        send(post("/api/v1/booking-requests/" + o.id() + "/disputes/" + dispute + "/cancel"), o.client(), "consumer", null, 409);

        assertThat(send(get("/api/v1/control/dispute-cases/" + dispute), "ctl", "control", null, 200).get("openedBy").asString()).isEqualTo("business");
        decide(dispute, ",\"orderAction\":\"cancel\"", 200);
        assertThat(orderStatus(o)).isEqualTo("cancelled");
        send(post("/api/v1/pro/jobs/" + o.id() + "/complete"), o.pro(), "pro", null, 409);
        assertThat(send(post(url), o.business(), "business", DISPUTE, 409).get("code").asString()).isEqualTo("invalid_state");
    }

    /** The order leaves "in progress" while the request is on its way: the answer follows the order, not what was read first. */
    private int disputeWhileTheOrderMoves(Order o, String url, String subject, String role, String movedTo) throws Exception {
        try (var db = DriverManager.getConnection(dbUrl(), dbUser(), dbPassword()); var pool = Executors.newSingleThreadExecutor()) {
            db.setAutoCommit(false);
            try (var move = db.prepareStatement("UPDATE booking_request SET status = ? WHERE id = ?")) {
                move.setString(1, movedTo);
                move.setObject(2, UUID.fromString(o.id()));
                move.executeUpdate();
            }
            var answer = pool.submit(() -> mvc.perform(post(url).with(BookingApiTest.as(subject, role)).contentType("application/json")
                    .content(DISPUTE)).andReturn().getResponse().getStatus());
            Thread.sleep(1000);
            db.commit();
            return answer.get(20, TimeUnit.SECONDS);
        }
    }

    @Test void aDisputeDoesNotSlipPastAnOrderThatIsJustEnding() throws Exception {
        Order byCompany = stuck(7), byClient = stuck(8);
        assertThat(disputeWhileTheOrderMoves(byCompany, "/api/v1/partner/booking-requests/" + byCompany.id() + "/disputes",
                byCompany.business(), "business", "completed")).isEqualTo(409);
        assertThat(disputeWhileTheOrderMoves(byClient, "/api/v1/booking-requests/" + byClient.id() + "/disputes",
                byClient.client(), "consumer", "cancelled")).isEqualTo(409);
    }

    @Test void aRejectedDisputeLeavesTheOrderInProgress() throws Exception {
        Order o = stuck(6);
        String dispute = send(post("/api/v1/booking-requests/" + o.id() + "/disputes"), o.client(), "consumer", DISPUTE, 201).get("id").asString();
        send(post("/api/v1/control/disputes/" + dispute + "/resolve"), "ctl", "control",
                "{\"outcome\":\"rejected\",\"resolution\":\"Оснований нет\"}", 200);
        assertThat(orderStatus(o)).isEqualTo("in_progress");
    }
}
