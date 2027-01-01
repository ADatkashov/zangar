package com.zangar.beauty;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.util.List;
import java.util.UUID;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** A blocked client starts nothing new; what already exists can still be read, cancelled and paid for. */
class ClientBlockApiTest extends BookingTestBase {
    @BeforeEach
    void reset() {
        jdbc.sql("DELETE FROM control_client_block").update();
        jdbc.sql("DELETE FROM control_operator").update();
    }

    private MockHttpServletRequestBuilder block(String subject) {
        return post("/api/v1/control/clients/" + subject + "/block").with(control())
                .contentType("application/json").content("{\"reason\":\"repeated no-shows\"}");
    }

    private long audited(String action, String subject) {
        return jdbc.sql("SELECT count(*) FROM control_audit_log WHERE action = :a AND target_id = :s")
                .param("a", action).param("s", subject).query(Long.class).single();
    }

    @Test
    void aBlockClosesNewActionsOnlyAndUnblockReopensThem() throws Exception {
        Salon salon = salon("Block");
        String master = specialist(salon, "Aida");
        String service = service(salon, "Cut", 5000, 30, 0);
        String consumer = "client-" + UUID.randomUUID();
        String visited = completed(salon, consumer, service, master, "10:00");
        String upcoming = book(consumer, service, master, slot("14:00"));

        ok(block(consumer));
        ok(block(consumer)); // idempotent: one audit row

        mvc.perform(booking(consumer, bookingJson(service, master, slot("16:00"))))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_blocked"));
        mvc.perform(post("/api/v1/consumer/appointments/" + upcoming + "/reschedule").with(as(consumer, "consumer"))
                        .contentType("application/json").content("{\"slotStart\":\"" + slot("17:00") + "\"}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_blocked"));
        mvc.perform(post("/api/v1/consumer/appointments/" + visited + "/review").with(as(consumer, "consumer"))
                        .contentType("application/json").content("{\"rating\":5}"))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_blocked"));
        mvc.perform(get("/api/v1/consumer/appointments/" + visited).with(as(consumer, "consumer")))
                .andExpect(status().isOk());
        ok(post("/api/v1/consumer/appointments/" + upcoming + "/cancel").with(as(consumer, "consumer")));
        mvc.perform(get("/api/v1/control/clients/blocked").with(control()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].subject").value(consumer));

        mvc.perform(post("/api/v1/control/clients/" + consumer + "/unblock").with(control()))
                .andExpect(status().isNoContent());
        mvc.perform(post("/api/v1/control/clients/" + consumer + "/unblock").with(control()))
                .andExpect(status().isNoContent());
        book(consumer, service, master, slot("16:00"));
        assertThat(audited("client.blocked", consumer)).isOne();
        assertThat(audited("client.unblocked", consumer)).isOne();
    }

    @Test
    void onlyAPermittedOperatorBlocksARealClient() throws Exception {
        Salon salon = salon("Rights");
        String master = specialist(salon, "Aida");
        String service = service(salon, "Cut", 5000, 30, 0);
        String consumer = "client-" + UUID.randomUUID();
        book(consumer, service, master, slot("10:00"));
        String analyst = "op-" + UUID.randomUUID();
        ok(post("/api/v1/control/admins").with(control()).contentType("application/json")
                .content("{\"subject\":\"" + analyst + "\",\"displayName\":\"Op\",\"role\":\"analyst\"}"));

        var asAnalyst = jwt().jwt(j -> j.subject(analyst).audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
        mvc.perform(post("/api/v1/control/clients/" + consumer + "/block").with(asAnalyst)
                .contentType("application/json").content("{\"reason\":\"x\"}")).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/clients/" + consumer + "/block").with(as(consumer, "consumer"))
                .contentType("application/json").content("{\"reason\":\"x\"}")).andExpect(status().isForbidden());
        mvc.perform(block("nobody")).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/control/clients/" + consumer + "/block").with(control())
                .contentType("application/json").content("{\"reason\":\" \"}")).andExpect(status().isBadRequest());
        assertThat(jdbc.sql("SELECT count(*) FROM control_client_block").query(Long.class).single()).isZero();
    }

    @Test
    void erasingTheClientKeepsTheBlockWithoutItsReason() throws Exception {
        Salon salon = salon("Erase");
        String master = specialist(salon, "Aida");
        String service = service(salon, "Cut", 5000, 30, 0);
        String consumer = "client-" + UUID.randomUUID();
        completed(salon, consumer, service, master, "10:00");
        ok(block(consumer));

        jdbc.sql("SELECT beauty_erase_subject(:s)").param("s", consumer).query((rs, i) -> 0).list();

        assertThat(jdbc.sql("SELECT reason FROM control_client_block WHERE subject = :s").param("s", consumer)
                .query(String.class).single()).isEqualTo("erased");
    }
}
