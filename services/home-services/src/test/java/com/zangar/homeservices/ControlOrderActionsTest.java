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
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;

/** Operator cancel, reschedule and communications on an order (044, 045, 046; ADR-018). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlOrderActionsTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private RequestPostProcessor operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')").param("s", s).param("r", role).update();
        return OperatorRbacTest.operator(s);
    }

    private record Order(UUID id, String consumer, UUID offer) {}

    private Order order(int days, int hour) throws Exception {
        var h = new BookingApiTest();
        h.mvc = mvc;
        String biz = h.partner();
        UUID offer = h.offer(biz, "oa-" + BookingApiTest.uid().replaceAll("[0-9]", "x"), "Электрик");
        String consumer = "oc-" + BookingApiTest.uid();
        JsonNode b = h.body(h.book(consumer, "key-" + BookingApiTest.uid(), offer, BookingApiTest.slot(days, hour), 201));
        return new Order(UUID.fromString(b.get("id").asString()), consumer, offer);
    }

    private String orderStatus(UUID id) {
        return jdbc.sql("SELECT status FROM booking_request WHERE id = :i").param("i", id).query(String.class).single();
    }

    private long events(UUID id, String action, String role) {
        return jdbc.sql("SELECT count(*) FROM booking_event WHERE booking_id = :i AND action = :a AND actor_role = :r").param("i", id).param("a", action).param("r", role).query(Long.class).single();
    }

    private static String cancelBody(String category, String reason) { return "{\"category\":\"" + category + "\",\"reason\":\"" + reason + "\"}"; }

    @Test void cancelNeedsPermissionKeyAndReasonThenUsesTheStateMachineWithAudit() throws Exception {
        Order o = order(5, 10);
        String url = "/api/v1/control/booking-requests/" + o.id() + "/cancel";
        mvc.perform(post(url).header("Idempotency-Key", "cancel-" + BookingApiTest.uid()).contentType("application/json").content(cancelBody("other", "Duplicate order")))
                .andExpect(status().isUnauthorized());
        mvc.perform(post(url).with(BookingApiTest.as("c", "consumer")).header("Idempotency-Key", "cancel-key-1").contentType("application/json").content(cancelBody("other", "Duplicate order")))
                .andExpect(status().isForbidden());
        var support = operator("support");
        mvc.perform(post(url).with(operator("analyst")).header("Idempotency-Key", "cancel-key-1").contentType("application/json").content(cancelBody("other", "Duplicate order")))
                .andExpect(status().isForbidden());
        mvc.perform(post(url).with(support).contentType("application/json").content(cancelBody("other", "Duplicate order")))
                .andExpect(status().isBadRequest()).andExpect(jsonPath("$.code").value("invalid_idempotency_key"));
        mvc.perform(post(url).with(support).header("Idempotency-Key", "cancel-key-1").contentType("application/json").content(cancelBody("other", "no")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_reason"));
        mvc.perform(post(url).with(support).header("Idempotency-Key", "cancel-key-1").contentType("application/json").content(cancelBody("bogus", "Duplicate order")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_category"));
        assertThat(orderStatus(o.id())).isEqualTo("pending");

        String key = "cancel-" + BookingApiTest.uid();
        mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json").content(cancelBody("other", "Duplicate order")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("cancelled")).andExpect(jsonPath("$.replayed").value(false));
        assertThat(orderStatus(o.id())).isEqualTo("cancelled");
        assertThat(events(o.id(), "cancel", "control")).isEqualTo(1);
        assertThat(jdbc.sql("SELECT cancel_reason_category FROM booking_request WHERE id = :i").param("i", o.id()).query(String.class).single()).isEqualTo("other");
        // replay with the same key and payload: same answer, no second event, no second audit row
        mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json").content(cancelBody("other", "Duplicate order")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.replayed").value(true));
        assertThat(events(o.id(), "cancel", "control")).isEqualTo(1);
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'order.cancel' AND resource_id = :t").param("t", o.id().toString()).query(Long.class).single()).isEqualTo(1);
        // same key, different payload
        mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json").content(cancelBody("price", "Another reason")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("idempotency_conflict"));
        // already cancelled: a new key is an invalid state, not a second cancellation
        mvc.perform(post(url).with(support).header("Idempotency-Key", "cancel-" + BookingApiTest.uid()).contentType("application/json").content(cancelBody("other", "Again please")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("invalid_state"));
        mvc.perform(post("/api/v1/control/booking-requests/" + UUID.randomUUID() + "/cancel").with(support).header("Idempotency-Key", "cancel-" + BookingApiTest.uid())
                .contentType("application/json").content(cancelBody("other", "Unknown order"))).andExpect(status().isNotFound());
    }

    @Test void rescheduleMovesTheSlotWithinTheMachineAndRejectsTakenSlots() throws Exception {
        Order o = order(6, 9);
        var support = operator("support");
        String url = "/api/v1/control/booking-requests/" + o.id() + "/reschedule";
        String body = "{\"slot\":\"" + BookingApiTest.slot(6, 11) + "\",\"reason\":\"Client asked by phone\"}";
        String key = "resch-" + BookingApiTest.uid();
        mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json").content(body))
                .andExpect(status().isOk()).andExpect(jsonPath("$.action").value("reschedule")).andExpect(jsonPath("$.status").value("pending"));
        assertThat(events(o.id(), "reschedule", "control")).isEqualTo(1);
        mvc.perform(post(url).with(support).header("Idempotency-Key", key).contentType("application/json").content(body))
                .andExpect(status().isOk()).andExpect(jsonPath("$.replayed").value(true));
        assertThat(events(o.id(), "reschedule", "control")).isEqualTo(1);
        mvc.perform(post(url).with(support).header("Idempotency-Key", "resch-" + BookingApiTest.uid()).contentType("application/json")
                .content("{\"slot\":\"" + BookingApiTest.slot(-2, 11) + "\",\"reason\":\"Past slot try\"}")).andExpect(status().is4xxClientError());
        mvc.perform(post(url).with(support).header("Idempotency-Key", "resch-" + BookingApiTest.uid()).contentType("application/json")
                .content("{\"slot\":\"" + BookingApiTest.slot(6, 11) + "\",\"reason\":\"ok\"}")).andExpect(status().isUnprocessableEntity());
    }

    @Test void communicationsAndInternalNotesAreControlOnly() throws Exception {
        Order o = order(7, 10);
        var support = operator("support");
        String base = "/api/v1/control/booking-requests/" + o.id();
        mvc.perform(post(base + "/notes").with(support).contentType("application/json").content("{\"body\":\"Called the client, no answer\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.kind").value("internal_note"));
        mvc.perform(post(base + "/notes").with(support).contentType("application/json").content("{\"body\":\"   \"}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(post(base + "/notes").with(operator("analyst")).contentType("application/json").content("{\"body\":\"x\"}")).andExpect(status().isForbidden());
        mvc.perform(post(base + "/cancel").with(support).header("Idempotency-Key", "cancel-" + BookingApiTest.uid()).contentType("application/json").content(cancelBody("other", "Stopped by operator")))
                .andExpect(status().isOk());
        mvc.perform(get(base + "/communications").with(operator("analyst"))).andExpect(status().isOk());
        mvc.perform(get(base + "/communications").with(operator("catalog"))).andExpect(status().isOk());
        mvc.perform(get(base + "/communications").with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
        JsonNode feed = BookingApiTest.JSON.readTree(mvc.perform(get(base + "/communications").with(support)).andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        String kinds = feed.get("items").toString();
        assertThat(kinds).contains("internal_note").contains("operator_action").contains("order_event").contains("Called the client");
        // the client-facing timeline never carries the operator's text
        String timeline = mvc.perform(get("/api/v1/booking-requests/" + o.id() + "/events").with(BookingApiTest.as(o.consumer(), "consumer"))).andReturn().getResponse().getContentAsString();
        assertThat(timeline).doesNotContain("Called the client").doesNotContain("Stopped by operator");
        mvc.perform(get("/api/v1/control/booking-requests/" + UUID.randomUUID() + "/communications").with(support)).andExpect(status().isNotFound());
    }
}
