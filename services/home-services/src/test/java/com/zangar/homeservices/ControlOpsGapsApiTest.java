package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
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

/** Internal support notes (073), queue category filter (072), client and dispute CSV export (009, 067), banner image field (083). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlOpsGapsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private RequestPostProcessor operator(String role) {
        String s = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Seed', :r, 'seed')").param("s", s).param("r", role).update();
        return OperatorRbacTest.operator(s);
    }

    private UUID request(String tag) throws Exception {
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as("cons-" + tag, "consumer")).contentType("application/json")
                .content("{\"category\":\"app\",\"message\":\"Не работает " + tag + "\"}")).andExpect(status().isCreated());
        return id;
    }

    private long audited(String action, String resource) {
        return jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = :a AND resource_id = :r")
                .param("a", action).param("r", resource).query(Long.class).single();
    }

    @Test void internalNotesArePermittedPagedAuditedAndHiddenFromTheCustomer() throws Exception {
        String tag = BookingApiTest.uid();
        UUID id = request(tag);
        String url = "/api/v1/control/support-requests/" + id + "/notes";
        var support = operator("support");
        mvc.perform(get(url).with(operator("analyst"))).andExpect(status().isForbidden());
        mvc.perform(post(url).with(operator("finance")).contentType("application/json").content("{\"body\":\"x\"}")).andExpect(status().isForbidden());
        mvc.perform(get(url).with(BookingApiTest.as("cons-" + tag, "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(url).with(support)).andExpect(status().isOk()).andExpect(jsonPath("$.total").value(0));
        mvc.perform(post(url).with(support).contentType("application/json").content("{\"body\":\"  \"}")).andExpect(status().isBadRequest());
        mvc.perform(post(url).with(support).contentType("application/json").content("{\"body\":\"" + "a".repeat(1001) + "\"}"))
                .andExpect(status().isBadRequest());
        mvc.perform(post(url).with(support).contentType("application/json").content("{\"body\":\" Позвонил мастеру \"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.body").value("Позвонил мастеру"));
        mvc.perform(post(url).with(support).contentType("application/json").content("{\"body\":\"Второе\"}")).andExpect(status().isCreated());
        mvc.perform(get(url).with(support).param("limit", "1").param("offset", "1")).andExpect(jsonPath("$.total").value(2))
                .andExpect(jsonPath("$.items.length()").value(1)).andExpect(jsonPath("$.items[0].body").value("Второе"));
        mvc.perform(get(url).with(support).param("limit", "0")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/support-requests/" + UUID.randomUUID() + "/notes").with(support)).andExpect(status().isNotFound());
        assertThat(audited("support.note", id.toString())).isEqualTo(2);
        String thread = mvc.perform(get("/api/v1/me/support-requests/" + id + "/messages").with(BookingApiTest.as("cons-" + tag, "consumer")))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        assertThat(thread).doesNotContain("Позвонил");

        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("q", tag).param("category", "app"))
                .andExpect(jsonPath("$.total").value(1));
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("q", tag).param("category", "payment"))
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/control/support/queue").with(BookingApiTest.control()).param("category", "bogus")).andExpect(status().isBadRequest());
    }

    @Test void exportsNeedThePermissionAreCsvAndAreAudited() throws Exception {
        new JobFlow(mvc).jobAtArrived(8);
        var support = operator("support");
        mvc.perform(get("/api/v1/control/clients/export").with(operator("catalog"))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/clients/export").with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
        String clients = mvc.perform(get("/api/v1/control/clients/export").with(support)).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        assertThat(clients).contains("client_id,name,orders,first_order_at,last_order_at,blocked").doesNotContain("phone");
        String disputes = mvc.perform(get("/api/v1/control/dispute-cases/export").with(support).param("status", "open")).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        assertThat(disputes).contains("dispute_id,order_number").doesNotContain("consumer");
        mvc.perform(get("/api/v1/control/dispute-cases/export").with(support).param("status", "bogus")).andExpect(status().isBadRequest());
        assertThat(audited("dispute.export", "disputes")).isPositive();
        assertThat(jdbc.sql("SELECT count(*) FROM control_audit_log WHERE action = 'client.exported'").query(Long.class).single()).isPositive();
    }

    @Test void bannerWithoutAnImageHasNoImageUrl() throws Exception {
        String body = mvc.perform(post("/api/v1/control/banners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"titleRu\":\"Тест\",\"titleKk\":\"Тест\",\"titleEn\":\"Test\",\"ctaRu\":\"Открыть\",\"ctaKk\":\"Ашу\",\"ctaEn\":\"Open\",\"actionType\":\"catalog\",\"active\":false}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.imageUrl").doesNotExist()).andReturn().getResponse().getContentAsString();
        String id = BookingApiTest.JSON.readTree(body).get("id").asString();
        jdbc.sql("DELETE FROM home_banner WHERE id = CAST(:id AS uuid)").param("id", id).update();
    }
}
