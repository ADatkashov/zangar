package com.zangar.homeservices;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;

/** Support requests end to end: customer creates (idempotent), Control answers once, customer reads the reply; ownership, limit, roles. */
@SpringBootTest
@AutoConfigureMockMvc
class SupportApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    static String user() { return "s-" + UUID.randomUUID().toString().substring(0, 12); }

    static String body(String category, String message) { return "{\"category\":\"" + category + "\",\"message\":\"" + message + "\"}"; }

    @Test void createRetryAnswerAndCustomerSeesReply() throws Exception {
        String u = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("app", "  Не открывается экран  ")))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.status").value("open")).andExpect(jsonPath("$.message").value("Не открывается экран")).andExpect(jsonPath("$.reply").doesNotExist());
        // A retry returns the stored request, never a duplicate.
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("app", "Не открывается экран")))
                .andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(u, "consumer"))).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/control/support-requests").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + id + "')].message").value("Не открывается экран"));
        mvc.perform(post("/api/v1/control/support-requests/" + id + "/reply").with(BookingApiTest.control()).contentType("application/json").content("{\"reply\":\"Обновите приложение\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("answered"));
        mvc.perform(post("/api/v1/control/support-requests/" + id + "/reply").with(BookingApiTest.control()).contentType("application/json").content("{\"reply\":\"Ещё раз\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_answered"));
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(u, "consumer"))).andExpect(jsonPath("$[0].status").value("answered")).andExpect(jsonPath("$[0].reply").value("Обновите приложение"));
        mvc.perform(get("/api/v1/control/support-requests").with(BookingApiTest.control())).andExpect(jsonPath("$[?(@.id=='" + id + "')]").isEmpty());
        mvc.perform(post("/api/v1/control/support-requests/" + UUID.randomUUID() + "/reply").with(BookingApiTest.control()).contentType("application/json").content("{\"reply\":\"x\"}"))
                .andExpect(status().isNotFound());
    }

    @Test void foreignIdsAndForeignOrdersAreNotFound() throws Exception {
        String a = user(), b = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(a, "consumer")).contentType("application/json").content(body("other", "Мой вопрос"))).andExpect(status().isCreated());
        mvc.perform(put("/api/v1/me/support-requests/" + id).with(BookingApiTest.as(b, "consumer")).contentType("application/json").content(body("other", "Взлом чужого")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("support_request_not_found"));
        mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as(b, "consumer"))).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(b, "consumer")).contentType("application/json")
                .content("{\"category\":\"order\",\"bookingId\":\"" + UUID.randomUUID() + "\",\"message\":\"Про заказ\"}")).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("booking_not_found"));
    }

    @Test void validationLimitAndRoles() throws Exception {
        String u = user();
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("other", "abc"))).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("spam", "Достаточно длинный текст"))).andExpect(status().isBadRequest());
        for (int i = 0; i < 5; i++)
            mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("other", "Вопрос номер " + i))).andExpect(status().isCreated());
        mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as(u, "consumer")).contentType("application/json").content(body("other", "Шестой вопрос")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("support_limit"));
        for (String role : List.of("business", "pro", "control")) {
            mvc.perform(get("/api/v1/me/support-requests").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
            mvc.perform(put("/api/v1/me/support-requests/" + UUID.randomUUID()).with(BookingApiTest.as("x-" + role, role)).contentType("application/json").content(body("other", "Вопрос роли"))).andExpect(status().isForbidden());
        }
        for (String role : List.of("consumer", "business", "pro")) {
            mvc.perform(get("/api/v1/control/support-requests").with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
            mvc.perform(post("/api/v1/control/support-requests/" + UUID.randomUUID() + "/reply").with(BookingApiTest.as("x-" + role, role)).contentType("application/json").content("{\"reply\":\"x\"}")).andExpect(status().isForbidden());
        }
        mvc.perform(get("/api/v1/me/support-requests")).andExpect(status().isUnauthorized());
    }
}
