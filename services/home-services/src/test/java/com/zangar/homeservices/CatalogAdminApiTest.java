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
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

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

    @Test
    @org.springframework.transaction.annotation.Transactional
    void clientDirectoryCanReachBeyondLegacyCap(@Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc) throws Exception {
        JobFlow.Job job = new JobFlow(mvc).jobAtArrived(13);
        String prefix = "page-" + job.id() + "-";
        String dashboard = "/api/v1/control/dashboard";
        JsonNode before = json(mvc.perform(get(dashboard).with(BookingApiTest.control())).andExpect(status().isOk()).andReturn());
        jdbc.sql("""
                INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment,
                                             status, idempotency_key, created_at, slot_minutes)
                SELECT gen_random_uuid(), offer_id, partner_id, :prefix || i, slot_start, street, apartment,
                       'cancelled', gen_random_uuid()::text, now() - i * interval '1 hour', slot_minutes
                FROM booking_request CROSS JOIN generate_series(1, 501) AS i WHERE id = :booking
                """).param("prefix", prefix).param("booking", job.id()).update();
        JsonNode after = json(mvc.perform(get(dashboard).with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.asOf").isNotEmpty()).andExpect(jsonPath("$.buckets[0].subject").doesNotExist()).andReturn());
        org.assertj.core.api.Assertions.assertThat(after.get("clients").asLong() - before.get("clients").asLong()).isEqualTo(501);
        org.assertj.core.api.Assertions.assertThat(bucketTotal(after) - bucketTotal(before)).isEqualTo(501);
        org.assertj.core.api.Assertions.assertThat(after.get("needsAttention")).isEqualTo(before.get("needsAttention"));
        mvc.perform(get("/api/v1/control/clients/page").with(BookingApiTest.control()).param("q", prefix)
                        .param("offset", "500").param("limit", "10"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.matched").value(501))
                .andExpect(jsonPath("$.items.length()").value(1))
                .andExpect(jsonPath("$.items[0].subject").value(prefix + "501"));
    }

    @Test void dashboardInsightsAreControlOnlyAggregatesWithValidatedWindow() throws Exception {
        String url = "/api/v1/control/dashboard/insights";
        mvc.perform(get(url).with(BookingApiTest.as("c-1", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(url).with(BookingApiTest.control()).param("days", "30")).andExpect(status().isOk())
                .andExpect(jsonPath("$.turnoverTenge").isNumber()).andExpect(jsonPath("$.paidOrders").isNumber())
                .andExpect(jsonPath("$.reviews").isNumber()).andExpect(jsonPath("$.cities").isArray())
                .andExpect(jsonPath("$.cities.length()").value(org.hamcrest.Matchers.lessThanOrEqualTo(5)));
        mvc.perform(get(url).with(BookingApiTest.control()).param("days", "0")).andExpect(status().isUnprocessableEntity());
        mvc.perform(get(url).with(BookingApiTest.control()).param("days", "91")).andExpect(status().isUnprocessableEntity());
        mvc.perform(get(url).with(BookingApiTest.control()).param("ago", "61")).andExpect(status().isUnprocessableEntity());
    }

    @Test void controlEventsFeedIsControlOnlyPagedAndCountsAreConsistent() throws Exception {
        new JobFlow(mvc).jobAtArrived(14);
        String url = "/api/v1/control/events";
        mvc.perform(get(url).with(BookingApiTest.as("c-1", "consumer"))).andExpect(status().isForbidden());
        JsonNode page = json(mvc.perform(get(url).with(BookingApiTest.control()).param("limit", "5")).andExpect(status().isOk())
                .andExpect(jsonPath("$.items").isArray()).andExpect(jsonPath("$.items[0].subject").doesNotExist())
                .andExpect(jsonPath("$.items[0].code").isNotEmpty()).andReturn());
        JsonNode c = page.get("counts");
        long sum = c.get("critical").asLong() + c.get("warning").asLong() + c.get("confirmation").asLong() + c.get("info").asLong();
        org.assertj.core.api.Assertions.assertThat(page.get("total").asLong()).isEqualTo(sum);
        org.assertj.core.api.Assertions.assertThat(page.get("items").size()).isLessThanOrEqualTo(5);
        org.assertj.core.api.Assertions.assertThat(sum).isGreaterThan(0);
        mvc.perform(get(url).with(BookingApiTest.control()).param("severity", "info")).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(c.get("info").asLong()));
        mvc.perform(get(url).with(BookingApiTest.control()).param("severity", "bogus")).andExpect(status().isUnprocessableEntity());
        mvc.perform(get(url).with(BookingApiTest.control()).param("days", "0")).andExpect(status().isUnprocessableEntity());
        mvc.perform(get(url).with(BookingApiTest.control()).param("limit", "101")).andExpect(status().isUnprocessableEntity());
    }

    private static long bucketTotal(JsonNode dashboard) {
        long count = 0;
        for (JsonNode bucket : dashboard.get("buckets")) count += bucket.get("orders").asLong();
        return count;
    }

    @Test void onlyControlMayManage() throws Exception {
        for (String url : new String[] {"/api/v1/control/categories", "/api/v1/control/services", "/api/v1/control/clients", "/api/v1/control/clients/page", "/api/v1/control/dashboard"}) {
            mvc.perform(get(url)).andExpect(status().isUnauthorized());
            for (String role : new String[] {"consumer", "business", "pro"})
                mvc.perform(get(url).with(BookingApiTest.as("x-" + role, role))).andExpect(status().isForbidden());
        }
    }
}
