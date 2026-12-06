package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import java.util.concurrent.*;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

/** Server-side saved addresses: ownership, idempotency, limit, validation and role checks against real PostgreSQL. */
@SpringBootTest
@AutoConfigureMockMvc
class AddressApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    static RequestPostProcessor as(String sub, String role) {
        return jwt().jwt(j -> j.subject(sub)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    static String user() { return "u-" + UUID.randomUUID().toString().substring(0, 12); }

    static String json(String label, String street, String apt) {
        return "{\"label\":\"" + label + "\",\"street\":\"" + street + "\",\"apartment\":\"" + apt + "\"}";
    }

    @Test void createListReplaceDeleteAndSurvivesNewSession() throws Exception {
        String u = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/addresses/" + id).with(as(u, "consumer")).contentType("application/json").content(json("Дом", "  Абая 10  ", "5")))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.street").value("Абая 10"));
        // The same request again (a retry) replaces, never duplicates.
        mvc.perform(put("/api/v1/me/addresses/" + id).with(as(u, "consumer")).contentType("application/json").content(json("Дом", "Абая 12", "")))
                .andExpect(status().isOk());
        // "Another device" = a fresh token of the same subject sees the same data.
        mvc.perform(get("/api/v1/me/addresses").with(as(u, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].street").value("Абая 12")).andExpect(jsonPath("$[0].id").value(id.toString()));
        mvc.perform(delete("/api/v1/me/addresses/" + id).with(as(u, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(delete("/api/v1/me/addresses/" + id).with(as(u, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/addresses").with(as(u, "consumer"))).andExpect(jsonPath("$.length()").value(0));
    }

    @Test void otherUsersAddressIsInvisibleAndUntouchable() throws Exception {
        String a = user(), b = user();
        UUID id = UUID.randomUUID();
        mvc.perform(put("/api/v1/me/addresses/" + id).with(as(a, "consumer")).contentType("application/json").content(json("", "Секрет 1", ""))).andExpect(status().isCreated());
        mvc.perform(get("/api/v1/me/addresses").with(as(b, "consumer"))).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(put("/api/v1/me/addresses/" + id).with(as(b, "consumer")).contentType("application/json").content(json("", "Взлом", "")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("address_not_found"));
        mvc.perform(delete("/api/v1/me/addresses/" + id).with(as(b, "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/me/addresses").with(as(a, "consumer"))).andExpect(jsonPath("$[0].street").value("Секрет 1"));
    }

    @Test void limitValidationAndRoles() throws Exception {
        String u = user();
        for (int i = 0; i < 10; i++)
            mvc.perform(put("/api/v1/me/addresses/" + UUID.randomUUID()).with(as(u, "consumer")).contentType("application/json").content(json("", "Улица " + i, ""))).andExpect(status().isCreated());
        mvc.perform(put("/api/v1/me/addresses/" + UUID.randomUUID()).with(as(u, "consumer")).contentType("application/json").content(json("", "Лишний", "")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("address_limit"));
        String v = user();
        mvc.perform(put("/api/v1/me/addresses/" + UUID.randomUUID()).with(as(v, "consumer")).contentType("application/json").content(json("", "   ", ""))).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/me/addresses/" + UUID.randomUUID()).with(as(v, "consumer")).contentType("application/json").content("{\"label\":\"" + "x".repeat(41) + "\",\"street\":\"a\"}")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/me/addresses/not-a-uuid").with(as(v, "consumer")).contentType("application/json").content(json("", "a", ""))).andExpect(status().isBadRequest());
        for (String role : List.of("business", "pro", "control"))
            mvc.perform(get("/api/v1/me/addresses").with(as(v, role))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/me/addresses")).andExpect(status().isUnauthorized());
    }

    @Test void concurrentCreatesNeverExceedTheLimit() throws Exception {
        String u = user();
        ExecutorService pool = Executors.newFixedThreadPool(8);
        List<Future<Integer>> results = new java.util.ArrayList<>();
        CountDownLatch go = new CountDownLatch(1);
        for (int i = 0; i < 16; i++) {
            int n = i;
            results.add(pool.submit(() -> {
                go.await();
                return mvc.perform(put("/api/v1/me/addresses/" + UUID.randomUUID()).with(as(u, "consumer")).contentType("application/json").content(json("", "Ул " + n, "")))
                        .andReturn().getResponse().getStatus();
            }));
        }
        go.countDown();
        int created = 0;
        for (var f : results) if (f.get() == 201) created++;
        pool.shutdown();
        assertThat(created).isEqualTo(10);
        mvc.perform(get("/api/v1/me/addresses").with(as(u, "consumer"))).andExpect(jsonPath("$.length()").value(10));
    }
}
