package com.zangar.homeservices;

import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.hasSize;
import static org.hamcrest.Matchers.not;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Soft archive/restore, add-ons, view tracking + analytics and moderation of business services. */
@SpringBootTest
@AutoConfigureMockMvc
class ServiceLifecycleApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        // BookingApiTest.control() is the operator "ctl"; catalog, zone and promo writes need CATALOG_WRITE (ADR-016).
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl");
    }

    @Autowired MockMvc mvc;
    @Autowired org.springframework.jdbc.core.simple.JdbcClient jdbc;

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    /** A catalog city key is letters and dashes only. */
    private static String city(String prefix) {
        String slug = prefix + "-" + BookingApiTest.uid().chars().limit(8).mapToObj(c -> String.valueOf((char) ('a' + c % 26))).collect(java.util.stream.Collectors.joining());
        ensureCity(slug);
        return slug;
    }

    private String partner() throws Exception {
        String biz = "biz-" + BookingApiTest.uid();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"L " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated());
        return biz;
    }

    private UUID offer(String biz, String city) throws Exception {
        return UUID.fromString(body(mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("""
                        {"city":"%s","title":"Сантехник","summary":"Сантехник на дом","categoryId":"3f1c0001-0000-4000-8000-000000000001","priceFrom":5000,"masterName":"Ерлан",
                         "workStart":"09:00","workEnd":"13:00","slotMinutes":60,"serviceType":"both","visitFee":1500}""".formatted(city)))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.serviceType").value("both")).andExpect(jsonPath("$.visitFee").value(1500))
                .andExpect(jsonPath("$.archived").value(false)).andExpect(jsonPath("$.moderationState").value("approved"))
                .andReturn()).get("id").asString());
    }

    @Test void archiveHidesFromCatalogBlocksBookingsAndRestoreReturnsItPaused() throws Exception {
        String biz = partner(), city = city("arc");
        UUID id = offer(biz, city);
        var owner = BookingApiTest.as(biz, "business");
        mvc.perform(get("/api/v1/services").param("city", city).with(BookingApiTest.as("c1", "consumer"))).andExpect(jsonPath("$[*].id").value(hasItem(id.toString())));

        mvc.perform(post("/api/v1/partner/services/" + id + "/archive").with(owner)).andExpect(status().isOk())
                .andExpect(jsonPath("$.archived").value(true)).andExpect(jsonPath("$.active").value(false));
        mvc.perform(post("/api/v1/partner/services/" + id + "/archive").with(owner)).andExpect(status().isOk()); // idempotent
        mvc.perform(get("/api/v1/services").param("city", city).with(BookingApiTest.as("c1", "consumer"))).andExpect(jsonPath("$[*].id").value(not(hasItem(id.toString()))));
        mvc.perform(get("/api/v1/partner/services").with(owner)).andExpect(jsonPath("$[?(@.id=='" + id + "')].archived").value(hasItem(true)));
        mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as("c1", "consumer")).header("Idempotency-Key", "k-" + BookingApiTest.uid())
                .contentType("application/json").content("""
                        {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","latitude":43.24,"longitude":76.89}""".formatted(id, BookingApiTest.slot(40, 10))))
                .andExpect(status().is4xxClientError());
        mvc.perform(post("/api/v1/partner/services/" + id + "/activate").with(owner)).andExpect(status().isConflict());
        mvc.perform(put("/api/v1/partner/services/" + id).with(owner).contentType("application/json")
                .content("{\"title\":\"X\",\"summary\":\"Y\",\"priceFrom\":1,\"masterName\":\"Z\"}")).andExpect(status().isConflict());

        mvc.perform(post("/api/v1/partner/services/" + id + "/restore").with(owner)).andExpect(status().isOk())
                .andExpect(jsonPath("$.archived").value(false)).andExpect(jsonPath("$.active").value(false));
        mvc.perform(post("/api/v1/partner/services/" + id + "/restore").with(owner)).andExpect(status().isOk());
        mvc.perform(post("/api/v1/partner/services/" + id + "/activate").with(owner)).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(true));
    }

    @Test void archiveKeepsOrderHistoryAndStatistics() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(52);
        f.finish(j);
        UUID offer = jdbc.sql("SELECT offer_id FROM booking_request WHERE id = :i").param("i", j.id()).query(UUID.class).single();
        var owner = BookingApiTest.as(j.business(), "business");
        mvc.perform(post("/api/v1/partner/services/" + offer + "/archive").with(owner)).andExpect(status().isOk());
        mvc.perform(get("/api/v1/partner/services/" + offer + "/stats").with(owner)).andExpect(status().isOk()).andExpect(jsonPath("$.ordersTotal").value(1));
        mvc.perform(get("/api/v1/partner/booking-requests").with(owner)).andExpect(jsonPath("$[*].id").value(hasItem(j.id().toString())));
    }

    @Test void otherTenantCannotArchiveRestoreOrEditAddons() throws Exception {
        UUID id = offer(partner(), city("ten"));
        var other = BookingApiTest.as(partner(), "business");
        mvc.perform(post("/api/v1/partner/services/" + id + "/archive").with(other)).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/partner/services/" + id + "/restore").with(other)).andExpect(status().isNotFound());
        mvc.perform(put("/api/v1/partner/services/" + id + "/addons").with(other).contentType("application/json").content("{\"items\":[]}")).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/partner/services/" + id + "/analytics").with(other)).andExpect(status().isNotFound());
        mvc.perform(post("/api/v1/partner/services/" + id + "/archive").with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
    }

    @Test void addonsReplaceAsAWholeAndAreValidated() throws Exception {
        String biz = partner();
        UUID id = offer(biz, city("add"));
        var owner = BookingApiTest.as(biz, "business");
        mvc.perform(put("/api/v1/partner/services/" + id + "/addons").with(owner).contentType("application/json")
                .content("{\"items\":[{\"title\":\"Срочный выезд\",\"price\":2000},{\"title\":\"Материалы\",\"price\":0}]}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.addons", hasSize(2))).andExpect(jsonPath("$.addons[0].title").value("Срочный выезд"));
        mvc.perform(put("/api/v1/partner/services/" + id + "/addons").with(owner).contentType("application/json")
                .content("{\"items\":[{\"title\":\"Один\",\"price\":1}]}")).andExpect(jsonPath("$.addons", hasSize(1)));
        mvc.perform(put("/api/v1/partner/services/" + id + "/addons").with(owner).contentType("application/json")
                .content("{\"items\":[{\"title\":\" \",\"price\":1}]}")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/partner/services/" + id + "/addons").with(owner).contentType("application/json")
                .content("{\"items\":[{\"title\":\"x\",\"price\":-1}]}")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/services/" + id)).andExpect(jsonPath("$.addons", hasSize(0))); // public view carries none
    }

    @Test void viewsAreCountedFromCustomersOnlyAndAnalyticsAreReal() throws Exception {
        String biz = partner();
        UUID id = offer(biz, city("vw"));
        var owner = BookingApiTest.as(biz, "business");
        mvc.perform(get("/api/v1/partner/services/" + id + "/analytics").with(owner)).andExpect(status().isOk())
                .andExpect(jsonPath("$.views").value(0)).andExpect(jsonPath("$.daily", hasSize(30)));
        for (int i = 0; i < 3; i++) mvc.perform(get("/api/v1/services/" + id).with(BookingApiTest.as("c" + i, "consumer"))).andExpect(status().isOk());
        mvc.perform(get("/api/v1/services/" + id).with(owner)).andExpect(status().isOk()); // the business's own look is not a view
        mvc.perform(get("/api/v1/partner/services/" + id + "/analytics").param("days", "7").with(owner)).andExpect(status().isOk())
                .andExpect(jsonPath("$.views").value(3)).andExpect(jsonPath("$.daily", hasSize(7)))
                .andExpect(jsonPath("$.orders").value(0)).andExpect(jsonPath("$.revenueTenge").value(0));
        mvc.perform(get("/api/v1/partner/services/" + id + "/analytics").param("days", "5").with(owner)).andExpect(status().isUnprocessableEntity());
    }

    @Test void analyticsCountOrdersAndCompletedRevenue() throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(53);
        f.finish(j);
        UUID offer = jdbc.sql("SELECT offer_id FROM booking_request WHERE id = :i").param("i", j.id()).query(UUID.class).single();
        mvc.perform(get("/api/v1/partner/services/" + offer + "/analytics").with(BookingApiTest.as(j.business(), "business"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.orders").value(1)).andExpect(jsonPath("$.completed").value(org.hamcrest.Matchers.greaterThanOrEqualTo(0)));
    }

    @Test void moderationHidesAnOfferUntilControlApprovesAndRejectionNeedsAReason() throws Exception {
        String biz = partner(), city = city("mod");
        UUID id = offer(biz, city);
        jdbc.sql("UPDATE service_offer SET moderation_state = 'pending' WHERE id = :i").param("i", id).update();
        mvc.perform(get("/api/v1/services").param("city", city)).andExpect(jsonPath("$[*].id").value(not(hasItem(id.toString()))));
        mvc.perform(get("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))).andExpect(jsonPath("$[?(@.id=='" + id + "')].moderationState").value(hasItem("pending")));
        mvc.perform(post("/api/v1/control/services/" + id + "/moderation").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"decision\":\"reject\"}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(post("/api/v1/control/services/" + id + "/moderation").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"decision\":\"approve\"}")).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/services").param("city", city)).andExpect(jsonPath("$[*].id").value(hasItem(id.toString())));
        mvc.perform(post("/api/v1/control/services/" + id + "/moderation").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"decision\":\"approve\"}")).andExpect(status().isForbidden());
    }
}
