package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Client directory, privacy gates, audit of personal views and the service-side block (ADR-017). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlClientsApiTest extends IntegrationBase {
    static final String BOOT = "cl-boot-" + BookingApiTest.uid();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.control.bootstrap-super-admins", () -> BOOT + ",ctl");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    static RequestPostProcessor as(String subject) { return OperatorRbacTest.operator(subject); }

    String operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')").param("s", s).param("r", role).update();
        return s;
    }

    long audits(String action, String target) {
        return jdbc.sql("SELECT count(*) FROM control_audit_log WHERE action = :a AND target_id = :t").param("a", action).param("t", target).query(Long.class).single();
    }

    @Test void overviewOrdersAddressesAndFeedbackExposeOnlyServiceOwnedData() throws Exception {
        var job = new JobFlow(mvc).jobAtArrived(20);
        String client = job.client();
        jdbc.sql("INSERT INTO user_profile (subject, display_name) VALUES (:s, 'Aigerim S.')").param("s", client).update();
        String support = operator("support");
        String base = "/api/v1/control/clients/" + client;
        mvc.perform(get(base).with(as(support))).andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Aigerim S.")).andExpect(jsonPath("$.orders.total").value(1))
                .andExpect(jsonPath("$.orders.byStatus.arrived").value(1)).andExpect(jsonPath("$.block").doesNotExist())
                .andExpect(jsonPath("$.phone").doesNotExist()).andExpect(jsonPath("$.email").doesNotExist());
        assertThat(audits("client.viewed", client)).isEqualTo(1);
        mvc.perform(get(base + "/orders").with(as(support))).andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].id").value(job.id().toString())).andExpect(jsonPath("$.items[0].orderNumber").isNotEmpty())
                .andExpect(jsonPath("$.items[0].street").doesNotExist()).andExpect(jsonPath("$.items[0].note").doesNotExist())
                .andExpect(jsonPath("$.items[0].city").value("jobflow-city"));
        mvc.perform(get(base + "/addresses").with(as(support))).andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].street").value("ул. Абая 10")).andExpect(jsonPath("$.items[0].apartment").value("25"))
                .andExpect(jsonPath("$.items[0].orders").value(1)).andExpect(jsonPath("$.items[0].latitude").doesNotExist());
        assertThat(audits("client.addresses_viewed", client)).isEqualTo(1);
        mvc.perform(get(base + "/feedback").with(as(support))).andExpect(status().isOk()).andExpect(jsonPath("$.kind").value("reviews"))
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get(base + "/feedback").param("kind", "disputes").with(as(support))).andExpect(status().isOk())
                .andExpect(jsonPath("$.kind").value("disputes")).andExpect(jsonPath("$.total").value(0));
        mvc.perform(get(base + "/feedback").param("kind", "x").with(as(support))).andExpect(status().isUnprocessableEntity());
        mvc.perform(get(base + "/orders").param("limit", "0").with(as(support))).andExpect(status().isUnprocessableEntity());
        mvc.perform(get("/api/v1/control/clients/nobody-" + BookingApiTest.uid()).with(as(support))).andExpect(status().isNotFound());
    }

    @Test void addressesAreNotVisibleToFinanceAndAnalystButCountersAre() throws Exception {
        var job = new JobFlow(mvc).jobAtArrived(21);
        String base = "/api/v1/control/clients/" + job.client();
        for (String role : new String[] {"finance", "analyst"}) {
            String s = operator(role);
            mvc.perform(get(base).with(as(s))).andExpect(status().isOk());
            mvc.perform(get(base + "/addresses").with(as(s))).andExpect(status().isForbidden());
            mvc.perform(post(base + "/block").with(as(s)).contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"x\"}")).andExpect(status().isForbidden());
        }
        for (String role : new String[] {"catalog"}) {
            String s = operator(role);
            mvc.perform(get(base).with(as(s))).andExpect(status().isForbidden());
        }
        mvc.perform(get(base).with(as("unassigned-" + BookingApiTest.uid()))).andExpect(status().isForbidden());
        mvc.perform(get(base).with(BookingApiTest.as("c-1", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(base)).andExpect(status().isUnauthorized());
    }

    @Test void blockStopsNewOrdersIsAuditedIdempotentAndReversible() throws Exception {
        var job = new JobFlow(mvc).jobAtArrived(22);
        String client = job.client();
        String support = operator("support");
        String base = "/api/v1/control/clients/" + client;
        String order = """
                {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","latitude":43.24,"longitude":76.89}"""
                .formatted(UUID.randomUUID(), BookingApiTest.slot(23, 10));
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + BookingApiTest.uid())
                .contentType(MediaType.APPLICATION_JSON).content(order)).andExpect(status().isNotFound());

        mvc.perform(post(base + "/block").with(as(support)).contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"  \"}")).andExpect(status().isBadRequest());
        mvc.perform(post(base + "/block").with(as(support)).contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"fake orders\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.reason").value("fake orders")).andExpect(jsonPath("$.blockedBy").value(support));
        mvc.perform(post(base + "/block").with(as(support)).contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"second try\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.reason").value("fake orders"));
        assertThat(audits("client.blocked", client)).isEqualTo(1);

        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + BookingApiTest.uid())
                .contentType(MediaType.APPLICATION_JSON).content(order)).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_blocked"));
        mvc.perform(get(base).with(as(support))).andExpect(jsonPath("$.block.reason").value("fake orders"));
        mvc.perform(get("/api/v1/control/clients/blocked").with(as(support))).andExpect(status().isOk())
                .andExpect(jsonPath("$.items[?(@.subject=='" + client + "')].reason").value(org.hamcrest.Matchers.hasItem("fake orders")));

        mvc.perform(post(base + "/unblock").with(as(support)).contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"resolved\"}")).andExpect(status().isNoContent());
        mvc.perform(post(base + "/unblock").with(as(support))).andExpect(status().isNoContent());
        mvc.perform(post(base + "/unblock").with(as(support)).contentType(MediaType.APPLICATION_JSON).content("{\"reason\":\"again\"}")).andExpect(status().isNoContent());
        assertThat(audits("client.unblocked", client)).isEqualTo(1);
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(client, "consumer")).header("Idempotency-Key", "k-" + BookingApiTest.uid())
                .contentType(MediaType.APPLICATION_JSON).content(order)).andExpect(status().isNotFound());
    }

    @Test void unknownClientsAndOperatorsCannotBeBlocked() throws Exception {
        String support = operator("support");
        mvc.perform(post("/api/v1/control/clients/ghost-" + BookingApiTest.uid() + "/block").with(as(support)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"reason\":\"x\"}")).andExpect(status().isNotFound());
        jdbc.sql("INSERT INTO user_profile (subject, display_name) VALUES (:s, 'Op') ON CONFLICT DO NOTHING").param("s", support).update();
        mvc.perform(post("/api/v1/control/clients/" + support + "/block").with(as(support)).contentType(MediaType.APPLICATION_JSON)
                .content("{\"reason\":\"x\"}")).andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("operator_subject"));
    }
}
