package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import tools.jackson.databind.JsonNode;

/** Control geography: districts, zones with polygon validation, and derived coverage (slots 099-101). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlGeoApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    @Autowired MockMvc mvc;

    private static String zoneBody(String name, String extra) {
        return "{\"city\":\"almaty\",\"name\":\"" + name + "\",\"color\":\"#22aa66\"," + extra
                + "\"polygon\":[{\"lat\":43.20,\"lon\":76.80},{\"lat\":43.20,\"lon\":76.90},{\"lat\":43.30,\"lon\":76.90},{\"lat\":43.30,\"lon\":76.80}]}";
    }

    private JsonNode json(String s) throws Exception { return BookingApiTest.JSON.readTree(s); }

    @Test void districtsAreUniquePerCityAndValidated() throws Exception {
        String name = "Район-" + BookingApiTest.uid();
        String body = "{\"city\":\"almaty\",\"nameRu\":\"" + name + "\",\"nameKk\":\"A\",\"nameEn\":\"A\"}";
        mvc.perform(post("/api/v1/control/geo/districts").with(BookingApiTest.control()).contentType("application/json").content(body))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.active").value(true));
        mvc.perform(post("/api/v1/control/geo/districts").with(BookingApiTest.control()).contentType("application/json").content(body))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("district_exists"));
        mvc.perform(post("/api/v1/control/geo/districts").with(BookingApiTest.control()).contentType("application/json")
                .content(body.replace("almaty", "nowhere"))).andExpect(status().isUnprocessableEntity());
        mvc.perform(post("/api/v1/control/geo/districts").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"city\":\"almaty\",\"nameRu\":\"\",\"nameKk\":\"A\",\"nameEn\":\"A\"}")).andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/control/geo/districts").with(BookingApiTest.as("biz", "business")).contentType("application/json").content(body))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/control/geo/districts").with(BookingApiTest.control()).param("city", "almaty"))
                .andExpect(status().isOk()).andExpect(jsonPath("$[?(@.nameRu=='" + name + "')]").isNotEmpty());
    }

    @Test void zoneLifecycleValidatesPolygonAndServesCoverage() throws Exception {
        String d = json(mvc.perform(post("/api/v1/control/geo/districts").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"city\":\"almaty\",\"nameRu\":\"Центр-" + BookingApiTest.uid() + "\",\"nameKk\":\"O\",\"nameEn\":\"C\"}"))
                .andReturn().getResponse().getContentAsString()).get("id").asString();
        String name = "Зона-" + BookingApiTest.uid();
        String created = mvc.perform(post("/api/v1/control/geo/zones").with(BookingApiTest.control()).contentType("application/json")
                .content(zoneBody(name, "\"districts\":[{\"districtId\":\"" + d + "\"}],")))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.allCategories").value(true)).andExpect(jsonPath("$.color").value("#22AA66"))
                .andExpect(jsonPath("$.polygon.length()").value(4)).andExpect(jsonPath("$.districts[0].districtId").value(d))
                .andReturn().getResponse().getContentAsString();
        JsonNode zone = json(created);
        assertThat(zone.get("areaKm2").asDouble()).isBetween(80.0, 100.0);
        String id = zone.get("id").asString();

        mvc.perform(post("/api/v1/control/geo/zones").with(BookingApiTest.control()).contentType("application/json").content(zoneBody(name, "")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("zone_exists"));
        mvc.perform(post("/api/v1/control/geo/zones").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"city\":\"almaty\",\"name\":\"bow\",\"polygon\":[{\"lat\":43.2,\"lon\":76.8},{\"lat\":43.3,\"lon\":76.9},{\"lat\":43.3,\"lon\":76.8},{\"lat\":43.2,\"lon\":76.9}]}"))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_polygon"));
        mvc.perform(post("/api/v1/control/geo/zones").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"city\":\"almaty\",\"name\":\"two\",\"polygon\":[{\"lat\":43.2,\"lon\":76.8},{\"lat\":43.3,\"lon\":76.9}]}"))
                .andExpect(status().isBadRequest());
        mvc.perform(post("/api/v1/control/geo/zones").with(BookingApiTest.control()).contentType("application/json")
                .content(zoneBody("x" + BookingApiTest.uid(), "\"allCategories\":false,")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("categories_required"));
        mvc.perform(post("/api/v1/control/geo/zones").with(BookingApiTest.control()).contentType("application/json")
                .content(zoneBody("y" + BookingApiTest.uid(), "\"districts\":[{\"districtId\":\"" + java.util.UUID.randomUUID() + "\"}],")))
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_district"));

        mvc.perform(put("/api/v1/control/geo/zones/" + id).with(BookingApiTest.control()).contentType("application/json")
                .content(zoneBody(name, "\"allCategories\":false,\"categoryIds\":[\"3f1c0001-0000-4000-8000-000000000001\"],\"active\":false,")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false)).andExpect(jsonPath("$.allCategories").value(false))
                .andExpect(jsonPath("$.categoryIds.length()").value(1)).andExpect(jsonPath("$.districts.length()").value(0));
        mvc.perform(put("/api/v1/control/geo/zones/" + id).with(BookingApiTest.control()).contentType("application/json")
                .content(zoneBody(name, "").replace("almaty", "astana"))).andExpect(status().is4xxClientError());
        mvc.perform(get("/api/v1/control/geo/zones/" + id).with(BookingApiTest.control())).andExpect(jsonPath("$.name").value(name));
        mvc.perform(get("/api/v1/control/geo/zones/" + java.util.UUID.randomUUID()).with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/geo/zones").with(BookingApiTest.control()).param("city", "almaty").param("status", "inactive").param("q", name))
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.inactive").value(1)).andExpect(jsonPath("$.items[0].id").value(id));
        mvc.perform(get("/api/v1/control/geo/zones").with(BookingApiTest.control()).param("status", "x")).andExpect(status().isBadRequest());

        // re-activate and link the district: it becomes covered by every category
        mvc.perform(put("/api/v1/control/geo/zones/" + id).with(BookingApiTest.control()).contentType("application/json")
                .content(zoneBody(name, "\"active\":true,\"districts\":[{\"districtId\":\"" + d + "\"}],"))).andExpect(status().isOk());
        JsonNode cov = json(mvc.perform(get("/api/v1/control/geo/coverage").with(BookingApiTest.control()).param("city", "almaty").param("days", "30"))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        JsonNode row = null;
        for (JsonNode r : cov.get("items")) {
            if (r.get("districtId").asString().equals(d)) { row = r; }
        }
        assertThat(row).isNotNull();
        assertThat(row.get("coveragePercent").asDouble()).isEqualTo(100.0);
        assertThat(row.get("partialOnly").asBoolean()).isFalse();
        mvc.perform(get("/api/v1/control/geo/coverage").with(BookingApiTest.control())).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/geo/coverage").with(BookingApiTest.control()).param("city", "almaty").param("days", "500")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/geo/coverage").with(BookingApiTest.as("biz", "business")).param("city", "almaty")).andExpect(status().isForbidden());
    }
}
