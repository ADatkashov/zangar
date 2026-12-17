package com.zangar.beauty;

import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.ObjectMapper;

/** Without a configured provider, media uploads must fail honestly instead of pretending success. */
@SpringBootTest
@AutoConfigureMockMvc
class MediaNotConfiguredApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    private static final UUID BARBER_CATEGORY = UUID.fromString("00000000-0000-4000-8000-000000000101");
    private static final ObjectMapper JSON = new ObjectMapper();

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    @BeforeEach
    void cleanup() {
        jdbc.sql("DELETE FROM user_notification_state").update();
        jdbc.sql("DELETE FROM review").update();
        jdbc.sql("DELETE FROM completion_confirmation").update();
        jdbc.sql("DELETE FROM appointment_event").update();
        jdbc.sql("DELETE FROM appointment_request").update();
        jdbc.sql("DELETE FROM specialist_time_off").update();
        jdbc.sql("DELETE FROM service_offer_image").update();
        jdbc.sql("DELETE FROM service_offer").update();
        jdbc.sql("DELETE FROM partner_schedule").update();
        jdbc.sql("DELETE FROM specialist").update();
        jdbc.sql("DELETE FROM partner_member").update();
        jdbc.sql("DELETE FROM partner").update();
    }

    private static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    private tools.jackson.databind.JsonNode body(MvcResult result) throws Exception {
        return JSON.readTree(result.getResponse().getContentAsString());
    }

    @Test
    void galleryPrepareWithoutStorageIs503() throws Exception {
        String biz = "biz-" + UUID.randomUUID();
        mvc.perform(post("/api/v1/control/partners")
                        .with(jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                                .authorities(new SimpleGrantedAuthority("ROLE_control")))
                        .contentType("application/json")
                        .content("{\"name\":\"A Salon\",\"city\":\"almaty\",\"memberSubject\":\"" + biz + "\"}"))
                .andExpect(status().isCreated());
        String serviceId = body(mvc.perform(post("/api/v1/partner/services").with(as(biz, "business"))
                        .contentType("application/json")
                        .content("{\"categoryId\":\"" + BARBER_CATEGORY + "\",\"titleRu\":\"Haircut\",\"priceType\":\"fixed\","
                                + "\"priceFromTenge\":5000,\"durationMinutes\":60,\"active\":true}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();

        mvc.perform(post("/api/v1/partner/services/" + serviceId + "/gallery").with(as(biz, "business"))
                        .contentType("application/json").content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":1024}"))
                .andExpect(status().isServiceUnavailable())
                .andExpect(jsonPath("$.code").value("storage_not_configured"));
    }
}
