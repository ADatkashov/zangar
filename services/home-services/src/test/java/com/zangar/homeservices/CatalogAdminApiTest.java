package com.zangar.homeservices;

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
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Control manages the catalog: categories, offer moderation and the client list. */
@SpringBootTest
@AutoConfigureMockMvc
class CatalogAdminApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    static final ObjectMapper JSON = new ObjectMapper();

    private JsonNode json(MvcResult r) throws Exception { return JSON.readTree(r.getResponse().getContentAsString()); }

    @Test void controlManagesCategoriesAndTheCatalogHonoursThem() throws Exception {
        String body = "{\"titleRu\":\"Окна\",\"titleKk\":\"Терезе\",\"titleEn\":\"Windows\",\"sortOrder\":5}";
        String id = json(mvc.perform(post("/api/v1/control/categories").with(BookingApiTest.control()).contentType("application/json").content(body))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.active").value(true)).andReturn()).get("id").asString();
        // seeded categories exist and customers see the active ones
        mvc.perform(get("/api/v1/categories").with(BookingApiTest.as("c-1", "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + id + "')].titleEn").value("Windows"));
        // hiding a category removes it from the customer list but not from Control's
        mvc.perform(put("/api/v1/control/categories/" + id).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"titleRu\":\"Окна\",\"titleKk\":\"Терезе\",\"titleEn\":\"Windows\",\"active\":false}")).andExpect(status().isOk());
        mvc.perform(get("/api/v1/categories").with(BookingApiTest.as("c-1", "consumer"))).andExpect(jsonPath("$[?(@.id=='" + id + "')]").isEmpty());
        mvc.perform(get("/api/v1/control/categories").with(BookingApiTest.control())).andExpect(jsonPath("$[?(@.id=='" + id + "')].active").value(false));
        mvc.perform(put("/api/v1/control/categories/00000000-0000-4000-8000-000000000999").with(BookingApiTest.control()).contentType("application/json")
                .content(body)).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/control/categories").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"titleRu\":\"\",\"titleKk\":\"x\",\"titleEn\":\"x\"}")).andExpect(status().isBadRequest());
    }

    @Test void controlModeratesOffersAndListsClients() throws Exception {
        JobFlow.Job j = new JobFlow(mvc).jobAtArrived(11);
        JsonNode list = json(mvc.perform(get("/api/v1/control/services").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[0].partnerName").isNotEmpty()).andReturn());
        String offer = list.get(0).get("id").asString();
        mvc.perform(post("/api/v1/control/services/" + offer + "/deactivate").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + offer + "')].active").value(false));
        mvc.perform(post("/api/v1/control/services/" + offer + "/activate").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[?(@.id=='" + offer + "')].active").value(true));
        mvc.perform(post("/api/v1/control/services/00000000-0000-4000-8000-000000000999/deactivate").with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/clients").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$[0].orders").isNumber()).andExpect(jsonPath("$[0].phone").doesNotExist())
                .andExpect(jsonPath("$[0].firstOrderAt").isNotEmpty());
        // a partner may only pick an existing active category
        mvc.perform(put("/api/v1/partner/services/" + offer).with(BookingApiTest.as(j.business(), "business")).contentType("application/json")
                .content("{\"title\":\"T\",\"summary\":\"S\",\"priceFrom\":1000,\"masterName\":\"M\",\"categoryId\":\"00000000-0000-4000-8000-000000000999\"}"))
                .andExpect(status().is4xxClientError());
    }

    @Test void clientPagesAreFilteredBeforeLimitingAndKeepGlobalCounts() throws Exception {
        String subject = new JobFlow(mvc).jobAtArrived(12).client();
        String path = "/api/v1/control/clients/page";
        for (String sort : new String[]{"name", "first", "last", "orders"}) {
            mvc.perform(get(path).with(BookingApiTest.control()).param("q", subject).param("activity", "recent")
                    .param("limit", "1").param("sort", sort)).andExpect(status().isOk())
                    .andExpect(jsonPath("$.matched").value(1)).andExpect(jsonPath("$.items[0].subject").value(subject))
                    .andExpect(jsonPath("$.items[0].phone").doesNotExist());
        }
        mvc.perform(get(path).with(BookingApiTest.control()).param("q", subject).param("offset", "1"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.matched").value(1)).andExpect(jsonPath("$.items").isEmpty());
        mvc.perform(get(path).with(BookingApiTest.control()).param("q", subject).param("activity", "inactive"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.matched").value(0))
                .andExpect(jsonPath("$.active").isNumber()).andExpect(jsonPath("$.recent").isNumber());
        for (String key : new String[]{"limit", "offset", "sort", "activity"}) {
            mvc.perform(get(path).with(BookingApiTest.control()).param(key, "-1")).andExpect(status().is(422));
        }
    }

    @Test void onlyControlMayManage() throws Exception {
        for (String url : new String[] {"/api/v1/control/categories", "/api/v1/control/services", "/api/v1/control/clients", "/api/v1/control/clients/page"}) {
            mvc.perform(get(url)).andExpect(status().isUnauthorized());
            for (String role : new String[] {"consumer", "business", "pro"})
                mvc.perform(get(url).with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
        }
    }
}
