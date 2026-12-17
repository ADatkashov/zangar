package com.zangar.beauty;

import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.containsString;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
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

/** Beauty catalog foundation: tenant resolution, salon services, specialists, schedule and Pro self-service. */
@SpringBootTest
@AutoConfigureMockMvc
class CatalogApiTest extends IntegrationBase {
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

    private static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private tools.jackson.databind.JsonNode body(MvcResult result) throws Exception {
        return JSON.readTree(result.getResponse().getContentAsString());
    }

    private String createPartner(String name, String city, String subject) throws Exception {
        String content = "{\"name\":\"" + name + "\",\"city\":\"" + city + "\",\"memberSubject\":\"" + subject + "\"}";
        return body(mvc.perform(post("/api/v1/control/partners").with(control())
                        .contentType("application/json").content(content))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private String createService(String subject, String title, boolean active) throws Exception {
        String content = "{\"categoryId\":\"" + BARBER_CATEGORY + "\",\"titleRu\":\"" + title
                + "\",\"priceType\":\"fixed\",\"priceFromTenge\":5000,\"durationMinutes\":60,\"bufferMinutes\":0,\"active\":" + active + "}";
        return body(mvc.perform(post("/api/v1/partner/services").with(as(subject, "business"))
                        .contentType("application/json").content(content))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    @Test
    void categoriesAreLocalizedAndLanguageIsValidated() throws Exception {
        mvc.perform(get("/api/v1/catalog/categories?lang=kk").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].code").value("barber"))
                .andExpect(jsonPath("$[0].title").value("Барбершоп"));
        mvc.perform(get("/api/v1/catalog/categories?lang=xx").with(as("consumer-1", "consumer")))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("invalid_language"));
    }

    @Test
    void catalogFiltersByCityAndHidesInactiveServices() throws Exception {
        String bizA = "biz-a-" + UUID.randomUUID();
        String bizB = "biz-b-" + UUID.randomUUID();
        createPartner("A Salon", "almaty", bizA);
        createPartner("B Salon", "astana", bizB);
        String visible = createService(bizA, "Haircut", true);
        String hidden = createService(bizA, "Hidden", false);
        createService(bizB, "Other city", true);

        mvc.perform(get("/api/v1/catalog/services?city=almaty&lang=ru").with(as("consumer-1", "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.items[0].id").value(visible))
                .andExpect(jsonPath("$.items[0].city").value("almaty"));
        mvc.perform(get("/api/v1/catalog/services/" + hidden).with(as("consumer-1", "consumer")))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("service_not_found"));
    }

    @Test
    void businessCreatesOwnServicesAndCannotModifyAnotherTenant() throws Exception {
        String bizA = "biz-a-" + UUID.randomUUID();
        String bizB = "biz-b-" + UUID.randomUUID();
        createPartner("A Salon", "almaty", bizA);
        createPartner("B Salon", "almaty", bizB);
        String service = createService(bizA, "Own service", true);
        String update = "{\"categoryId\":\"" + BARBER_CATEGORY + "\",\"titleRu\":\"Hijack\",\"priceType\":\"from\","
                + "\"priceFromTenge\":1,\"durationMinutes\":30,\"active\":true}";

        mvc.perform(put("/api/v1/partner/services/" + service).with(as(bizB, "business"))
                        .contentType("application/json").content(update))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("service_not_found"));
        mvc.perform(get("/api/v1/partner/services").with(as(bizB, "business")))
                .andExpect(status().isOk())
                .andExpect(content().string(not(containsString(service))));
        mvc.perform(get("/api/v1/partner/me").with(as("unlinked-" + UUID.randomUUID(), "business")))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.code").value("not_a_partner"));
    }

    @Test
    void specialistsAndScheduleAreTenantScoped() throws Exception {
        String bizA = "biz-a-" + UUID.randomUUID();
        String bizB = "biz-b-" + UUID.randomUUID();
        createPartner("A Salon", "almaty", bizA);
        createPartner("B Salon", "almaty", bizB);
        String specialist = body(mvc.perform(post("/api/v1/partner/specialists").with(as(bizA, "business"))
                        .contentType("application/json").content("{\"name\":\"Ada\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();

        mvc.perform(put("/api/v1/partner/specialists/" + specialist + "/availability").with(as(bizB, "business"))
                        .contentType("application/json").content("{\"available\":false}"))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.code").value("specialist_not_found"));
        mvc.perform(put("/api/v1/partner/schedule").with(as(bizA, "business"))
                        .contentType("application/json")
                        .content("{\"days\":[{\"weekday\":1,\"startTime\":\"09:00:00\",\"endTime\":\"10:00:00\"},{\"weekday\":1,\"startTime\":\"11:00:00\",\"endTime\":\"12:00:00\"}]}"))
                .andExpect(status().isBadRequest())
                .andExpect(jsonPath("$.code").value("invalid_schedule"));
        mvc.perform(put("/api/v1/partner/schedule").with(as(bizA, "business"))
                        .contentType("application/json")
                        .content("{\"days\":[{\"weekday\":1,\"startTime\":\"09:00:00\",\"endTime\":\"18:00:00\"}]}"))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/partner/schedule").with(as(bizA, "business")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$[0].weekday").value(1));
    }

    @Test
    void proMeResolvesLinkedSpecialistAndTogglesAvailability() throws Exception {
        String biz = "biz-a-" + UUID.randomUUID();
        String pro = "pro-a-" + UUID.randomUUID();
        createPartner("A Salon", "almaty", biz);
        String specialist = body(mvc.perform(post("/api/v1/partner/specialists").with(as(biz, "business"))
                        .contentType("application/json").content("{\"name\":\"Ada\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        jdbc.sql("UPDATE specialist SET subject = :subject WHERE id = CAST(:id AS uuid)")
                .param("subject", pro).param("id", specialist).update();

        mvc.perform(get("/api/v1/pro/me").with(as(pro, "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.partnerName").value("A Salon"))
                .andExpect(jsonPath("$.available").value(true));
        mvc.perform(put("/api/v1/pro/availability").with(as(pro, "pro"))
                        .contentType("application/json").content("{\"available\":false}"))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/pro/me").with(as(pro, "pro")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.available").value(false));
        mvc.perform(get("/api/v1/pro/me").with(as("consumer-1", "consumer")))
                .andExpect(status().isForbidden());
    }

    @Test
    void controlPartnerMemberSubjectCannotBeReused() throws Exception {
        String subject = "biz-dup-" + UUID.randomUUID();
        createPartner("A Salon", "almaty", subject);
        mvc.perform(post("/api/v1/control/partners").with(control())
                        .contentType("application/json")
                        .content("{\"name\":\"Other\",\"city\":\"almaty\",\"memberSubject\":\"" + subject + "\"}"))
                .andExpect(status().isConflict())
                .andExpect(jsonPath("$.code").value("partner_member_exists"));
    }
}
