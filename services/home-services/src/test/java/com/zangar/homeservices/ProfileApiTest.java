package com.zangar.homeservices;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;

/** User profile (display name): empty until set, replace, isolation between users, validation, roles. */
@SpringBootTest
@AutoConfigureMockMvc
class ProfileApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;

    static RequestPostProcessor as(String sub, String role) {
        return jwt().jwt(j -> j.subject(sub)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    static String user() { return "u-" + UUID.randomUUID().toString().substring(0, 12); }

    @Test void emptyThenSetThenReplaceAndOthersDoNotSeeIt() throws Exception {
        String a = user(), b = user();
        mvc.perform(get("/api/v1/me/profile").with(as(a, "consumer"))).andExpect(status().isOk()).andExpect(jsonPath("$.displayName").doesNotExist());
        mvc.perform(put("/api/v1/me/profile").with(as(a, "consumer")).contentType("application/json").content("{\"displayName\":\"  Айгерим  \"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.displayName").value("Айгерим"));
        mvc.perform(put("/api/v1/me/profile").with(as(a, "consumer")).contentType("application/json").content("{\"displayName\":\"Айгерим С.\"}")).andExpect(status().isOk());
        mvc.perform(get("/api/v1/me/profile").with(as(a, "consumer"))).andExpect(jsonPath("$.displayName").value("Айгерим С."));
        mvc.perform(get("/api/v1/me/profile").with(as(b, "consumer"))).andExpect(jsonPath("$.displayName").doesNotExist());
    }

    @Test void surnameIsStoredKeptWhenOmittedAndIsolated() throws Exception {
        String a = user(), b = user();
        mvc.perform(put("/api/v1/me/profile").with(as(a, "consumer")).contentType("application/json")
                        .content("{\"displayName\":\"Данияр\",\"surname\":\"  Сериков  \"}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.displayName").value("Данияр"))
                .andExpect(jsonPath("$.surname").value("Сериков"));
        // A later name-only update (older client) keeps the stored surname.
        mvc.perform(put("/api/v1/me/profile").with(as(a, "consumer")).contentType("application/json").content("{\"displayName\":\"Данияр Б.\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.surname").value("Сериков"));
        mvc.perform(get("/api/v1/me/profile").with(as(a, "consumer")))
                .andExpect(jsonPath("$.surname").value("Сериков"));
        mvc.perform(get("/api/v1/me/profile").with(as(b, "consumer"))).andExpect(jsonPath("$.surname").doesNotExist());
        // City change keeps both name parts; an oversized surname is refused.
        mvc.perform(put("/api/v1/me/profile/city").with(as(a, "consumer")).contentType("application/json").content("{\"city\":\"astana\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.surname").value("Сериков"));
        mvc.perform(put("/api/v1/me/profile").with(as(a, "consumer")).contentType("application/json")
                        .content("{\"displayName\":\"Данияр\",\"surname\":\"" + "y".repeat(61) + "\"}"))
                .andExpect(status().isBadRequest());
    }

    @Test void validationAndRoles() throws Exception {
        String a = user();
        for (String bad : List.of("{\"displayName\":\"   \"}", "{\"displayName\":\"" + "x".repeat(61) + "\"}", "{}"))
            mvc.perform(put("/api/v1/me/profile").with(as(a, "consumer")).contentType("application/json").content(bad)).andExpect(status().isBadRequest());
        for (String role : List.of("business", "pro", "control"))
            mvc.perform(get("/api/v1/me/profile").with(as(a, role))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/me/profile")).andExpect(status().isUnauthorized());
    }

    @Test void citiesListAndSettingTheUsersCity() throws Exception {
        String a = user();
        mvc.perform(get("/api/v1/me/geo/cities?lang=kk").with(as(a, "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].slug").value("almaty"))
                .andExpect(jsonPath("$[0].name").value("Алматы"))
                .andExpect(jsonPath("$[?(@.slug=='astana')].name").value("Астана"))
                .andExpect(jsonPath("$.length()").value(6));
        mvc.perform(get("/api/v1/me/geo/cities?lang=xx").with(as(a, "consumer"))).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/me/profile").with(as(a, "consumer"))).andExpect(jsonPath("$.city").value("almaty"));
        mvc.perform(put("/api/v1/me/profile/city").with(as(a, "consumer")).contentType("application/json").content("{\"city\":\"Astana\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.city").value("astana"));
        mvc.perform(get("/api/v1/me/profile").with(as(a, "consumer"))).andExpect(jsonPath("$.city").value("astana"));
        mvc.perform(put("/api/v1/me/profile/city").with(as(a, "consumer")).contentType("application/json").content("{\"city\":\"nowhere-xyz\"}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("city_not_found"));
        mvc.perform(put("/api/v1/me/profile/city").with(as(a, "business")).contentType("application/json").content("{\"city\":\"astana\"}"))
                .andExpect(status().isForbidden());
    }
}
