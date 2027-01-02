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
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Control specialist connection requests (027) and specialist services (032). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlSpecialistApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private JsonNode json(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private String partner(String sub) throws Exception {
        return json(mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Spec " + sub + "\",\"memberSubject\":\"" + sub + "\"}")).andExpect(status().isCreated()).andReturn())
                .get("id").asString();
    }

    private String specialist(String partner, String uid) throws Exception {
        return json(mvc.perform(post("/api/v1/control/partners/" + partner + "/specialists").with(BookingApiTest.control())
                .contentType("application/json").content("{\"name\":\"Спец " + uid + "\",\"memberSubject\":\"pro-" + uid + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private String requestId(String uid) throws Exception {
        return json(mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("q", uid))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].status").value("new"))
                .andReturn()).get("items").get(0).get("id").asString();
    }

    private String decide(String id, String body, int expected) throws Exception {
        return mvc.perform(post("/api/v1/control/specialist-requests/" + id + "/decision").with(BookingApiTest.control())
                .contentType("application/json").content(body)).andExpect(status().is(expected)).andReturn().getResponse().getContentAsString();
    }

    @Test void newSpecialistsQueueAndControlDecides() throws Exception {
        String uid = BookingApiTest.uid();
        String spec = specialist(partner("biz-" + uid), uid);
        String id = requestId(uid);
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("status", "new").param("q", uid))
                .andExpect(jsonPath("$.items[0].specialistId").value(spec)).andExpect(jsonPath("$.items[0].partnerName").isNotEmpty())
                .andExpect(jsonPath("$.counts.created").isNumber());
        String company = json(mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("q", uid)).andReturn())
                .get("items").get(0).get("partnerId").asString();
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("partnerId", company).param("q", uid))
                .andExpect(jsonPath("$.total").value(1));
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("partnerId", UUID.randomUUID().toString()))
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("city", "nowhere").param("q", uid))
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("city", "Bad City"))
                .andExpect(status().isBadRequest());
        decide(id, "{\"decision\":\"in_review\"}", 200);
        decide(id, "{\"decision\":\"in_review\"}", 200);
        decide(id, "{\"decision\":\"rejected\"}", 422);
        decide(id, "{\"decision\":\"approved\"}", 200);
        assertThat(jdbc.sql("SELECT verified FROM specialist WHERE id = :id").param("id", UUID.fromString(spec)).query(Boolean.class).single()).isTrue();
        decide(id, "{\"decision\":\"approved\"}", 200);
        decide(id, "{\"decision\":\"rejected\",\"reason\":\"documents do not match\"}", 409);
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("status", "approved").param("q", uid))
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].decidedAt").isNotEmpty());
    }

    @Test void rejectionRestrictsTheSpecialistAndKeepsTheReason() throws Exception {
        String uid = BookingApiTest.uid();
        String spec = specialist(partner("biz-" + uid), uid);
        String id = requestId(uid);
        decide(id, "{\"decision\":\"rejected\",\"reason\":\"documents do not match\"}", 200);
        assertThat(jdbc.sql("SELECT restricted FROM specialist WHERE id = :id").param("id", UUID.fromString(spec)).query(Boolean.class).single()).isTrue();
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("status", "rejected").param("q", uid))
                .andExpect(jsonPath("$.items[0].reason").value("documents do not match"));
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE resource_id = :id AND action = 'specialist_request.rejected'")
                .param("id", id).query(Long.class).single()).isEqualTo(1);
    }

    @Test void queueValidatesInputAndIsControlOnly() throws Exception {
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("status", "bogus")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("limit", "0")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.as("biz-1", "business"))).andExpect(status().isForbidden());
        decide(UUID.randomUUID().toString(), "{\"decision\":\"approved\"}", 404);
        decide(UUID.randomUUID().toString(), "{\"decision\":\"maybe\"}", 400);
    }

    @Test void specialistServicesAreListedFilteredAndLinkedWithinOnePartner() throws Exception {
        String uid = BookingApiTest.uid();
        String partner = partner("biz-" + uid);
        String spec = specialist(partner, uid);
        String offer = json(mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"partnerId\":\"" + partner + "\",\"city\":\"almaty\",\"title\":\"Услуга " + uid + "\",\"summary\":\"S\","
                        + "\"categoryId\":\"" + ControlCatalogEditorApiTest.CATEGORY + "\",\"priceFrom\":15000,\"durationMinutes\":90}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        mvc.perform(get("/api/v1/control/specialist-requests").with(BookingApiTest.control()).param("city", "almaty").param("partnerId", partner))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1));
        String link = "/api/v1/control/specialists/" + spec + "/services/" + offer;
        mvc.perform(put(link).with(BookingApiTest.control()).contentType("application/json").content("{\"active\":true}")).andExpect(status().isNoContent());
        mvc.perform(put(link).with(BookingApiTest.control()).contentType("application/json").content("{\"active\":true}")).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/control/specialist-services").with(BookingApiTest.control()).param("specialistId", spec).param("sort", "price"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].offerId").value(offer))
                .andExpect(jsonPath("$.items[0].status").value("active")).andExpect(jsonPath("$.items[0].durationMinutes").value(90))
                .andExpect(jsonPath("$.items[0].reviews").value(0)).andExpect(jsonPath("$.items[0].categoryTitleEn").value("Electrical"));
        mvc.perform(put(link).with(BookingApiTest.control()).contentType("application/json").content("{\"active\":false}")).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/control/specialist-services").with(BookingApiTest.control()).param("specialistId", spec).param("status", "active"))
                .andExpect(jsonPath("$.total").value(0));
        mvc.perform(get("/api/v1/control/specialist-services").with(BookingApiTest.control()).param("q", uid).param("status", "inactive"))
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].status").value("inactive"));
        mvc.perform(get("/api/v1/control/specialist-services").with(BookingApiTest.control()).param("sort", "nope")).andExpect(status().isBadRequest());

        String otherOffer = json(mvc.perform(post("/api/v1/control/services").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"partnerId\":\"" + partner("biz-o" + uid) + "\",\"city\":\"almaty\",\"title\":\"Чужая\",\"summary\":\"S\","
                        + "\"categoryId\":\"" + ControlCatalogEditorApiTest.CATEGORY + "\",\"priceFrom\":1,\"durationMinutes\":60}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        mvc.perform(put("/api/v1/control/specialists/" + spec + "/services/" + otherOffer).with(BookingApiTest.control())
                .contentType("application/json").content("{\"active\":true}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(put("/api/v1/control/specialists/" + UUID.randomUUID() + "/services/" + offer).with(BookingApiTest.control())
                .contentType("application/json").content("{\"active\":true}")).andExpect(status().isNotFound());
        mvc.perform(put(link).with(BookingApiTest.control()).contentType("application/json").content("{}")).andExpect(status().isBadRequest());
    }
}
