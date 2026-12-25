package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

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
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;

/** Control finance 061-066 (payments, refunds, payouts, export) and dispute queue, card and decision with refund 067-073. */
@SpringBootTest
@AutoConfigureMockMvc
@TestPropertySource(properties = {"zangar.payments.mode=online", "zangar.payments.provider=mock", "zangar.payments.commission-bps=1000"})
class ControlFinanceDisputeApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private RequestPostProcessor operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')").param("s", s).param("r", role).update();
        return OperatorRbacTest.operator(s);
    }

    private JsonNode body(MvcResult r) throws Exception {
        return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString());
    }

    private record Paid(JobFlow.Job job, String intentId) {}

    /** A completed, confirmed job with an approved 15000 estimate and a succeeded mock payment (10% commission). */
    private Paid paid(int day) throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(day);
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/start").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/estimates").with(BookingApiTest.as(j.pro(), "pro")).contentType("application/json")
                .content("{\"kind\":\"estimate\",\"title\":\"Смеситель и работа\",\"amountTenge\":15000}")).andExpect(status().isCreated());
        JsonNode est = body(mvc.perform(get("/api/v1/me/orders/" + j.id() + "/documents/estimate").with(BookingApiTest.as(j.client(), "consumer")))
                .andExpect(status().isOk()).andReturn());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/estimates/" + est.get("lines").get(0).get("id").asString() + "/approve")
                .with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/pro/jobs/" + j.id() + "/complete").with(BookingApiTest.as(j.pro(), "pro"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/confirm-completion").with(BookingApiTest.as(j.client(), "consumer"))).andExpect(status().isOk());
        JsonNode intent = body(mvc.perform(post("/api/v1/me/orders/" + j.id() + "/payment-intents").with(BookingApiTest.as(j.client(), "consumer"))
                .header("Idempotency-Key", "cfd-" + BookingApiTest.uid())).andExpect(status().isCreated()).andReturn());
        String id = intent.get("id").asString();
        mvc.perform(post("/api/v1/me/payments/" + id + "/confirm").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json").content("{}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("succeeded"));
        return new Paid(j, id);
    }

    @Test void paymentsListDetailRefundPayoutsAndExportAreGuardedPagedAndAudited() throws Exception {
        Paid p = paid(52);
        var finance = operator("finance");
        String number = jdbc.sql("SELECT order_number FROM booking_request WHERE id = :i").param("i", p.job().id()).query(String.class).single();

        mvc.perform(get("/api/v1/control/finance/payments").with(operator("support"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/finance/payments").with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/finance/payments").with(finance).param("q", number)).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].intentId").value(p.intentId()))
                .andExpect(jsonPath("$.items[0].amountTenge").value(15000)).andExpect(jsonPath("$.items[0].consumerSubject").doesNotExist())
                .andExpect(jsonPath("$.summary.capturedTenge").value(15000)).andExpect(jsonPath("$.summary.commissionTenge").value(1500));
        mvc.perform(get("/api/v1/control/finance/payments").with(finance).param("q", number).param("status", "failed")).andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/control/finance/payments").with(finance).param("status", "bogus")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/finance/payments").with(finance).param("limit", "101")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/finance/payments").with(finance).param("from", "2026-05-02").param("to", "2026-05-01")).andExpect(status().isBadRequest());

        mvc.perform(get("/api/v1/control/finance/payments/" + p.intentId()).with(finance)).andExpect(status().isOk())
                .andExpect(jsonPath("$.payment.orderNumber").value(number)).andExpect(jsonPath("$.clientSubject").value(p.job().client()))
                .andExpect(jsonPath("$.partnerPayableTenge").value(13500)).andExpect(jsonPath("$.platformCommissionTenge").value(1500))
                .andExpect(jsonPath("$.refundableTenge").value(15000)).andExpect(jsonPath("$.settlement.length()").value(2));
        mvc.perform(get("/api/v1/control/finance/payments/" + UUID.randomUUID()).with(finance)).andExpect(status().isNotFound());

        // refund: needs FINANCE_WRITE, a UUID key and a reason; a replay moves no money twice
        String url = "/api/v1/control/finance/payments/" + p.intentId() + "/refund";
        String key = UUID.randomUUID().toString();
        String req = "{\"amountTenge\":4000,\"reason\":\"Скидка за задержку\"}";
        mvc.perform(post(url).with(operator("analyst")).header("Idempotency-Key", key).contentType("application/json").content(req)).andExpect(status().isForbidden());
        mvc.perform(post(url).with(finance).contentType("application/json").content(req)).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("invalid_idempotency_key"));
        mvc.perform(post(url).with(finance).header("Idempotency-Key", key).contentType("application/json").content("{\"amountTenge\":4000}")).andExpect(status().isBadRequest());
        for (int i = 0; i < 2; i++) {
            mvc.perform(post(url).with(finance).header("Idempotency-Key", key).contentType("application/json").content(req)).andExpect(status().isOk())
                    .andExpect(jsonPath("$.payment.refundedTenge").value(4000)).andExpect(jsonPath("$.payment.status").value("partially_refunded"))
                    .andExpect(jsonPath("$.refundableTenge").value(11000)).andExpect(jsonPath("$.refunds.length()").value(1))
                    .andExpect(jsonPath("$.refunds[0].reason").value("Скидка за задержку"));
        }
        mvc.perform(post(url).with(finance).header("Idempotency-Key", key).contentType("application/json").content("{\"amountTenge\":5000,\"reason\":\"Другая сумма\"}"))
                .andExpect(status().isConflict());
        mvc.perform(post(url).with(finance).header("Idempotency-Key", UUID.randomUUID().toString()).contentType("application/json")
                .content("{\"amountTenge\":99999,\"reason\":\"Слишком много\"}")).andExpect(status().isConflict());
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'finance.refund' AND resource_id = :r").param("r", p.intentId()).query(Long.class).single())
                .isEqualTo(1);

        mvc.perform(get("/api/v1/control/finance/refunds").with(finance).param("q", number)).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.refundedTenge").value(4000))
                .andExpect(jsonPath("$.items[0].amountTenge").value(4000)).andExpect(jsonPath("$.items[0].actorName").value("Seed"));

        UUID partner = jdbc.sql("SELECT b.partner_id FROM booking_request b WHERE b.id = :i").param("i", p.job().id()).query(UUID.class).single();
        mvc.perform(get("/api/v1/control/finance/payouts").with(finance)).andExpect(status().isOk()).andExpect(jsonPath("$.total").isNumber());
        mvc.perform(get("/api/v1/control/finance/payouts/" + partner).with(finance)).andExpect(status().isOk())
                .andExpect(jsonPath("$.partner.payableTenge").value(13500)).andExpect(jsonPath("$.partner.clawbackTenge").value(3600))
                .andExpect(jsonPath("$.partner.netTenge").value(9900)).andExpect(jsonPath("$.legs[0].orderNumber").value(number));
        mvc.perform(get("/api/v1/control/finance/payouts/" + UUID.randomUUID()).with(finance)).andExpect(status().isNotFound());

        for (String kind : new String[] {"payments", "refunds", "payouts"}) {
            String csv = mvc.perform(get("/api/v1/control/finance/export").with(finance).param("kind", kind)).andExpect(status().isOk())
                    .andExpect(org.springframework.test.web.servlet.result.MockMvcResultMatchers.header().string("X-Report-Truncated", "false"))
                    .andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
            assertThat(csv).startsWith("\uFEFF");
        }
        mvc.perform(get("/api/v1/control/finance/export").with(finance).param("kind", "everything")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/finance/export").with(operator("catalog")).param("kind", "payments")).andExpect(status().isForbidden());
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'finance.export'").query(Long.class).single()).isGreaterThanOrEqualTo(3);
    }

    private String openDispute(JobFlow.Job j) throws Exception {
        String d = mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/disputes").with(BookingApiTest.as(j.client(), "consumer")).contentType("application/json")
                .content("{\"reason\":\"quality\",\"description\":\"Розетка не работает\"}")).andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return BookingApiTest.JSON.readTree(d).get("id").asString();
    }

    @Test void disputeQueueCardAndDecisionWithRefundAreIdempotentAndAtomic() throws Exception {
        Paid p = paid(53);
        String did = openDispute(p.job());
        var support = operator("support");
        String base = "/api/v1/control/dispute-cases";
        String number = jdbc.sql("SELECT order_number FROM booking_request WHERE id = :i").param("i", p.job().id()).query(String.class).single();

        mvc.perform(get(base).with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(base).with(operator("catalog")).param("q", number)).andExpect(status().isOk());
        mvc.perform(get(base).with(operator("analyst")).param("q", number)).andExpect(status().isOk());
        mvc.perform(get(base).with(support).param("q", number).param("status", "open")).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].id").value(did)).andExpect(jsonPath("$.counts.open").isNumber())
                .andExpect(jsonPath("$.items[0].priceFrom").isNumber()).andExpect(jsonPath("$.items[0].currency").value("KZT"));
        mvc.perform(get(base).with(support).param("status", "bogus")).andExpect(status().isBadRequest());
        mvc.perform(get(base).with(support).param("sort", "random")).andExpect(status().isBadRequest());
        mvc.perform(get(base).with(support).param("limit", "0")).andExpect(status().isBadRequest());
        mvc.perform(get(base).with(support).param("q", number).param("status", "resolved")).andExpect(jsonPath("$.total").value(0));

        mvc.perform(get(base + "/" + did).with(support)).andExpect(status().isOk()).andExpect(jsonPath("$.orderNumber").value(number))
                .andExpect(jsonPath("$.clientSubject").value(p.job().client())).andExpect(jsonPath("$.payment.refundableTenge").value(15000))
                .andExpect(jsonPath("$.clientDisputes").value(1)).andExpect(jsonPath("$.status").value("open"))
                .andExpect(jsonPath("$.payment.commissionTenge").doesNotExist()).andExpect(jsonPath("$.payment.partnerPayableTenge").doesNotExist());
        mvc.perform(get(base + "/" + did).with(operator("super_admin"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.payment.commissionTenge").isNumber()).andExpect(jsonPath("$.payment.partnerPayableTenge").isNumber());
        mvc.perform(get(base + "/" + UUID.randomUUID()).with(support)).andExpect(status().isNotFound());

        String url = base + "/" + did + "/decision";
        String key = UUID.randomUUID().toString();
        String req = "{\"outcome\":\"resolved\",\"resolution\":\"Возврат за некачественную работу\",\"refundTenge\":6000}";
        mvc.perform(post(url).with(operator("finance")).header("Idempotency-Key", key).contentType("application/json").content(req)).andExpect(status().isForbidden());
        mvc.perform(post(url).with(support).contentType("application/json").content(req)).andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("invalid_idempotency_key"));
        mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json")
                .content("{\"outcome\":\"rejected\",\"resolution\":\"Отказ в споре\",\"refundTenge\":6000}")).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("refund_requires_resolution"));
        // a refund above the payment fails before anything is decided
        mvc.perform(post(url).with(support).header("Idempotency-Key", UUID.randomUUID().toString()).contentType("application/json")
                .content("{\"outcome\":\"resolved\",\"resolution\":\"Слишком большой возврат\",\"refundTenge\":99999}")).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("refund_exceeds_payment"));
        assertThat(jdbc.sql("SELECT status FROM dispute WHERE id = :d").param("d", UUID.fromString(did)).query(String.class).single()).isEqualTo("open");

        for (int i = 0; i < 2; i++) {
            mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json").content(req)).andExpect(status().isOk())
                    .andExpect(jsonPath("$.refundedTenge").value(6000)).andExpect(jsonPath("$.replayed").value(i == 1))
                    .andExpect(jsonPath("$.dispute.status").value("resolved")).andExpect(jsonPath("$.dispute.payment.refundedTenge").value(6000));
        }
        // same key, another payload, and another key on the decided dispute
        mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json")
                .content("{\"outcome\":\"resolved\",\"resolution\":\"Возврат за некачественную работу\",\"refundTenge\":7000}")).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("idempotency_conflict"));
        mvc.perform(post(url).with(support).header("Idempotency-Key", UUID.randomUUID().toString()).contentType("application/json").content(req)).andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("invalid_state"));
        assertThat(jdbc.sql("SELECT refunded_tenge FROM payment_intent WHERE id = :i").param("i", UUID.fromString(p.intentId())).query(Integer.class).single()).isEqualTo(6000);
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'dispute.resolved' AND resource_id = :r").param("r", did).query(Long.class).single()).isEqualTo(1);
        mvc.perform(get(base).with(support).param("q", number).param("status", "resolved")).andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].status").value("resolved"));
    }

    @Test void rejectionNeedsNoPaymentAndAUnpaidOrderCannotBeRefunded() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(54);
        f.finish(j);
        String did = openDispute(j);
        var support = operator("support");
        String url = "/api/v1/control/dispute-cases/" + did + "/decision";
        mvc.perform(post(url).with(support).header("Idempotency-Key", UUID.randomUUID().toString()).contentType("application/json")
                .content("{\"outcome\":\"resolved\",\"resolution\":\"Возврат без платежа\",\"refundTenge\":1000}")).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("no_refundable_payment"));
        mvc.perform(post(url).with(support).header("Idempotency-Key", UUID.randomUUID().toString()).contentType("application/json")
                .content("{\"outcome\":\"rejected\",\"resolution\":\"Недостаточно доказательств\"}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.refundedTenge").value(0)).andExpect(jsonPath("$.dispute.status").value("rejected"))
                .andExpect(jsonPath("$.dispute.resolvedByName").value("Seed"));
    }
}
