package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Support queue with SLA, priority and assignment (slots 074, 075). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlSupportSlaApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static org.springframework.test.web.servlet.request.RequestPostProcessor operator(String sub) {
        return org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt()
                .jwt(j -> j.subject(sub).audience(java.util.List.of("zangar-api", "zangar-control-api")))
                .authorities(new org.springframework.security.core.authority.SimpleGrantedAuthority("ROLE_control"));
    }

    private UUID request(String tag) throws Exception {
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as("cons-" + tag, "consumer")).contentType("application/json")
                .content("{\"category\":\"app\",\"message\":\"Не работает " + tag + "\"}")).andExpect(status().isCreated());
        return id;
    }

    @Test void queueShowsSlaDueAndOverdueAndFiltersWork() throws Exception {
        String tag = BookingApiTest.uid();
        UUID id = request(tag);
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("q", tag))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].priority").value("medium"))
                .andExpect(jsonPath("$.items[0].overdue").value(false)).andExpect(jsonPath("$.items[0].minutesLeft").isNumber())
                .andExpect(jsonPath("$.counts.open").isNumber());
        jdbc.sql("UPDATE support_request SET created_at = now() - interval '2 days' WHERE id = :id").param("id", id).update();
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("q", tag).param("overdue", "true"))
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].overdue").value(true));
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("q", tag).param("overdue", "false"))
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("status", "bogus")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("limit", "0")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());

        mvc.perform(get("/api/v1/control/support/sla").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.byPriority.length()").value(3)).andExpect(jsonPath("$.byPriority[0].priority").value("high"))
                .andExpect(jsonPath("$.byPriority[0].slaMinutes").value(60)).andExpect(jsonPath("$.overdue").isNumber());
        mvc.perform(get("/api/v1/control/support/sla").with(BookingApiTest.control()).param("days", "0")).andExpect(status().isBadRequest());
    }

    @Test void assignmentAndPriorityAreGuardedAndAnsweringKeepsSlaStats() throws Exception {
        String tag = BookingApiTest.uid();
        UUID id = request(tag);
        String base = "/api/v1/control/support-requests/" + id;
        mvc.perform(put(base + "/priority").with(BookingApiTest.control()).contentType("application/json").content("{\"priority\":\"high\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.priority").value("high"));
        mvc.perform(put(base + "/priority").with(BookingApiTest.control()).contentType("application/json").content("{\"priority\":\"urgent\"}"))
                .andExpect(status().isBadRequest());
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Support', 'support', 'seed')")
                .param("s", "op-" + tag).update();
        mvc.perform(put(base + "/assignment").with(operator("op-" + tag)).contentType("application/json")
                .content("{\"assigneeSubject\":\"someone-else\"}")).andExpect(status().isUnprocessableEntity())
                .andExpect(jsonPath("$.code").value("invalid_assignee"));
        mvc.perform(put(base + "/assignment").with(operator("op-" + tag)).contentType("application/json")
                .content("{\"assigneeSubject\":\"op-" + tag + "\"}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.assigneeSubject").value("op-" + tag));
        mvc.perform(get("/api/v1/control/support/queue").with(operator("op-" + tag)).param("assignee", "me").param("q", tag))
                .andExpect(jsonPath("$.total").value(1));
        mvc.perform(put(base + "/assignment").with(BookingApiTest.control()).contentType("application/json").content("{}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.assigneeSubject").doesNotExist());
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("assignee", "unassigned").param("q", tag))
                .andExpect(jsonPath("$.total").value(1));
        mvc.perform(put("/api/v1/control/support-requests/" + UUID.randomUUID() + "/assignment").with(BookingApiTest.control())
                .contentType("application/json").content("{}")).andExpect(status().isNotFound());

        mvc.perform(post(base + "/reply").with(BookingApiTest.control()).contentType("application/json").content("{\"reply\":\"Готово\"}"))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("q", tag).param("status", "answered"))
                .andExpect(jsonPath("$.items[0].minutesLeft").doesNotExist()).andExpect(jsonPath("$.items[0].overdue").value(false));
        mvc.perform(get("/api/v1/control/support/sla").with(BookingApiTest.control())).andExpect(jsonPath("$.withinSlaPercent").isNumber())
                .andExpect(jsonPath("$.averageFirstResponseMinutes").isNumber());
        mvc.perform(put(base + "/priority").with(BookingApiTest.as("c", "consumer")).contentType("application/json").content("{\"priority\":\"low\"}"))
                .andExpect(status().isForbidden());
    }
}
