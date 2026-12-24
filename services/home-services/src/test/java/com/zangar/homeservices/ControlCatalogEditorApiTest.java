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
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;

/** Control service editor (slots 054, 055, 060): create on behalf of a partner, edit, attributes, RBAC, validation and audit. */
@SpringBootTest
@AutoConfigureMockMvc
class ControlCatalogEditorApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    static final String CATEGORY = "3f1c0001-0000-4000-8000-000000000001";

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode json(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private String partner() throws Exception {
        String sub = "biz-" + BookingApiTest.uid();
        return json(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Editor " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated()).andReturn())
                .get("id").asString();
    }

    private String input(String partner, String id, String title, int minutes) {
        return """
                {"id":%s,"partnerId":%s,"city":"almaty","title":"%s","summary":"Установка кондиционера","categoryId":"%s",
                 "priceFrom":39000,"priceType":"fixed","durationMinutes":%d,"featured":false,"warrantyMonths":12,
                 "titleEn":"AC installation","titleKk":"  "}"""
                .formatted(id == null ? "null" : "\"" + id + "\"", partner == null ? "null" : "\"" + partner + "\"", title, CATEGORY, minutes);
    }

    @Test void controlCreatesEditsAndAuditsAService() throws Exception {
        String partner = partner();
        String id = UUID.randomUUID().toString();
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json").content(input(partner, id, "Установка", 150)))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.id").value(id)).andExpect(jsonPath("$.partnerId").value(partner))
                .andExpect(jsonPath("$.durationMinutes").value(150)).andExpect(jsonPath("$.priceType").value("fixed"))
                .andExpect(jsonPath("$.active").value(true)).andExpect(jsonPath("$.onlinePayment").value(true))
                .andExpect(jsonPath("$.titleKk").doesNotExist()).andExpect(jsonPath("$.titleEn").value("AC installation"));
        // a repeat with the same client id is idempotent and does not create a second service
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json").content(input(partner, id, "Установка", 150)))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.id").value(id));
        assertThat(jdbc.sql("SELECT count(*) FROM service_offer WHERE id = :id").param("id", UUID.fromString(id)).query(Long.class).single()).isEqualTo(1);
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content(input(partner(), id, "Чужая", 60))).andExpect(status().isConflict());

        mvc.perform(put("/api/v1/control/services/" + id).with(BookingApiTest.control()).contentType("application/json")
                .content(input(null, null, "Установка Pro", 90).replace("\"featured\":false", "\"featured\":true,\"active\":false,\"onlinePayment\":false")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.title").value("Установка Pro")).andExpect(jsonPath("$.durationMinutes").value(90))
                .andExpect(jsonPath("$.featured").value(true)).andExpect(jsonPath("$.active").value(false))
                .andExpect(jsonPath("$.onlinePayment").value(false)).andExpect(jsonPath("$.requiresVisit").value(true));
        mvc.perform(get("/api/v1/control/services/" + id).with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.partnerName").isNotEmpty()).andExpect(jsonPath("$.specialistCount").value(0));
        mvc.perform(put("/api/v1/control/services/" + id).with(BookingApiTest.control()).contentType("application/json")
                .content(input(partner(), null, "X", 90))).andExpect(status().isUnprocessableEntity());
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE resource_id = :id AND action IN ('service.create','service.update')")
                .param("id", id).query(Long.class).single()).isEqualTo(2);
    }

    @Test void validationAndAccessAreEnforcedServerSide() throws Exception {
        String partner = partner();
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content(input(partner, null, "", 60))).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content(input(partner, null, "Ok", 10))).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content(input(null, null, "Ok", 60))).andExpect(status().isUnprocessableEntity());
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content(input(partner, null, "Ok", 60).replace("almaty", "atlantis"))).andExpect(status().isUnprocessableEntity());
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content(input(UUID.randomUUID().toString(), null, "Ok", 60))).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/control/services").with(BookingApiTest.as("biz-x", "business")).contentType("application/json")
                .content(input(partner, null, "Ok", 60))).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/services/" + UUID.randomUUID()).with(BookingApiTest.control())).andExpect(status().isNotFound());
    }

    @Test void attributesAreReplacedHiddenAndNeverDuplicated() throws Exception {
        String id = json(mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content(input(partner(), null, "Атрибуты", 60))).andExpect(status().isCreated()).andReturn()).get("id").asString();
        String path = "/api/v1/control/services/" + id + "/attributes";
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"items\":[{\"code\":\"brand\",\"value\":\"Samsung\"},{\"code\":\"btu\",\"value\":\"12000\"}]}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].code").value("brand")).andExpect(jsonPath("$[1].sortOrder").value(1));
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"items\":[{\"code\":\"btu\",\"value\":\"18000\"}]}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].value").value("18000"));
        mvc.perform(get(path).with(BookingApiTest.control())).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/control/services/" + id).with(BookingApiTest.control())).andExpect(jsonPath("$.attributes[0].code").value("btu"));
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"items\":[{\"code\":\"btu\",\"value\":\"1\"},{\"code\":\"btu\",\"value\":\"2\"}]}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"items\":[{\"code\":\"Bad Code\",\"value\":\"1\"}]}")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/control/services/" + UUID.randomUUID() + "/attributes").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"items\":[]}")).andExpect(status().isNotFound());
        mvc.perform(put(path).with(BookingApiTest.control()).contentType("application/json").content("{\"items\":[]}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
    }

    @Test void durationCannotChangeWhileFutureRequestsHoldSlots() throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(13);
        UUID offer = jdbc.sql("SELECT offer_id FROM booking_request WHERE id = :id").param("id", job.id()).query(UUID.class).single();
        jdbc.sql("UPDATE service_offer SET city = 'almaty' WHERE id = :id").param("id", offer).update();
        mvc.perform(put("/api/v1/control/services/" + offer).with(BookingApiTest.control()).contentType("application/json")
                .content(input(null, null, "Электрик", 30))).andExpect(status().isConflict());
    }
}
