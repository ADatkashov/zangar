package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import tools.jackson.databind.JsonNode;

/** Guest reads of salons and published reviews, and consumer favorites. */
class PublicSalonApiTest extends BookingTestBase {

    private String review(Salon salon, String consumer, String service, String master, String time, int rating) throws Exception {
        String id = completed(salon, consumer, service, master, time);
        return ok(post("/api/v1/consumer/appointments/" + id + "/review").with(as(consumer, "consumer"))
                .contentType("application/json").content("{\"rating\":" + rating + ",\"comment\":\"Fine " + rating + "\"}"))
                .get("id").asString();
    }

    private void publish(String reviewId) throws Exception {
        ok(put("/api/v1/control/reviews/" + reviewId + "/publication").with(control())
                .contentType("application/json").content("{\"published\":true}"));
    }

    private List<String> names(String query) throws Exception {
        JsonNode page = ok(get("/api/v1/public/salons" + query));
        return page.get("items").valueStream().map(item -> item.get("name").asString()).toList();
    }

    @Test
    void guestsSearchFilterSortAndPage() throws Exception {
        Salon near = salon("Near", 43.2400, 76.8900);
        Salon far = salon("Far", 43.3400, 76.9900);
        Salon empty = salon("Empty");
        String master = specialist(near, "Aigerim");
        String cut = service(near, "Cut", 5000, 60, 0);
        service(far, "Manicure", 4000, 60, 0, NAILS);
        publish(review(near, "consumer-1", cut, master, "10:00", 4));
        review(near, "consumer-2", cut, master, "12:00", 1);

        assertThat(names("")).containsExactly("Near", "Far");
        assertThat(names("?sort=name")).containsExactly("Far", "Near");
        assertThat(names("?sort=distance&lat=43.34&lon=76.99")).containsExactly("Far", "Near");
        assertThat(names("?categoryId=" + NAILS)).containsExactly("Far");
        assertThat(names("?query=aiger")).containsExactly("Near");
        assertThat(names("?query=manic")).containsExactly("Far");
        assertThat(names("?query=nea")).containsExactly("Near");
        assertThat(names("?city=astana")).isEmpty();
        assertThat(empty.id()).isNotBlank();

        JsonNode page = ok(get("/api/v1/public/salons?size=1&sort=distance&lat=43.24&lon=76.89"));
        assertThat(page.get("total").asInt()).isEqualTo(2);
        assertThat(page.get("hasNext").asBoolean()).isTrue();
        JsonNode card = page.get("items").get(0);
        assertThat(card.get("ratingAverage").asDouble()).isEqualTo(4.0);
        assertThat(card.get("ratingCount").asInt()).isEqualTo(1);
        assertThat(card.get("minPriceTenge").asInt()).isEqualTo(5000);
        assertThat(card.get("distanceMeters").asInt()).isBetween(0, 50);
        assertThat(card.get("logoUrl").isNull()).isTrue();
        assertThat(card.at("/todayHours/endTime").asString()).startsWith("20:00");
        JsonNode unrated = ok(get("/api/v1/public/salons?query=manic")).get("items").get(0);
        assertThat(unrated.get("ratingAverage").isNull()).isTrue();
        assertThat(unrated.get("distanceMeters").isNull()).isTrue();

        mvc.perform(get("/api/v1/public/salons?sort=distance")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/public/salons?lat=43")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/public/salons?size=500")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/public/categories?lang=en")).andExpect(status().isOk()).andExpect(jsonPath("$[0].title").value("Barbershop"));
    }

    @Test
    void availableTodayNeedsAMasterAndWorkingTime() throws Exception {
        Salon open = salon("Open");
        Salon noMaster = salon("NoMaster");
        Salon closed = salon("Closed");
        specialist(open, "Ada");
        specialist(closed, "Ben");
        for (Salon salon : List.of(open, noMaster, closed)) service(salon, "Cut", 5000, 5, 0);
        schedule(open.biz(), "00:00:00", "23:59:00");
        jdbc.sql("DELETE FROM partner_schedule WHERE partner_id = CAST(:id AS uuid)").param("id", closed.id()).update();

        // In the last minutes of the salon's day no visit fits any more.
        if (java.time.LocalTime.now(ZONE).isBefore(java.time.LocalTime.of(23, 30))) {
            assertThat(names("?availableToday=true")).containsExactly("Open");
        }
        assertThat(names("")).containsExactlyInAnyOrder("Open", "NoMaster", "Closed");
    }

    @Test
    void detailAndReviewsExposeOnlyPublicFields() throws Exception {
        Salon salon = salon("Fade");
        String master = specialist(salon, "Ada");
        String cut = service(salon, "Cut", 5000, 60, 0);
        publish(review(salon, "secret-consumer", cut, master, "10:00", 5));
        review(salon, "other-consumer", cut, master, "12:00", 1);

        JsonNode detail = ok(get("/api/v1/public/salons/" + salon.id()));
        assertThat(detail.get("salon").get("name").asString()).isEqualTo("Fade");
        assertThat(detail.get("workingHours")).hasSize(7);
        assertThat(detail.get("services").get(0).get("title").asString()).isEqualTo("Cut");
        assertThat(detail.get("gallery")).isEmpty();
        JsonNode publicMaster = detail.get("specialists").get(0);
        assertThat(publicMaster.propertyNames()).containsExactlyInAnyOrder("id", "name", "photoUrl");

        String reviews = mvc.perform(get("/api/v1/public/salons/" + salon.id() + "/reviews"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1))
                .andExpect(jsonPath("$.ratingAverage").value(5.0))
                .andExpect(jsonPath("$.items[0].comment").value("Fine 5"))
                .andReturn().getResponse().getContentAsString();
        assertThat(reviews).doesNotContain("consumer", "appointment", "Fine 1");

        jdbc.sql("UPDATE partner SET active = false").update();
        mvc.perform(get("/api/v1/public/salons/" + salon.id())).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/public/salons/" + salon.id() + "/reviews")).andExpect(status().isNotFound());
        assertThat(names("")).isEmpty();
    }

    @Test
    void anonymousAccessStopsAtPublicReads() throws Exception {
        mvc.perform(get("/api/v1/consumer/favorites/salons")).andExpect(status().isUnauthorized());
        mvc.perform(get("/api/v1/catalog/services")).andExpect(status().isUnauthorized());
        mvc.perform(post("/api/v1/public/salons")).andExpect(status().isUnauthorized());
    }

    @Test
    void favoritesAreIdempotentAndPrivate() throws Exception {
        Salon salon = salon("Fade");
        service(salon, "Cut", 5000, 60, 0);
        String path = "/api/v1/consumer/favorites/salons/" + salon.id();
        for (int i = 0; i < 2; i++) mvc.perform(put(path).with(as("consumer-1", "consumer"))).andExpect(status().isNoContent());

        mvc.perform(get("/api/v1/consumer/favorites/salons").with(as("consumer-1", "consumer")))
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].id").value(salon.id()));
        mvc.perform(get("/api/v1/consumer/favorites/salons").with(as("consumer-2", "consumer")))
                .andExpect(jsonPath("$.length()").value(0));
        mvc.perform(delete(path).with(as("consumer-2", "consumer"))).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/consumer/favorites/salons").with(as("consumer-1", "consumer")))
                .andExpect(jsonPath("$.length()").value(1));
        mvc.perform(put(path).with(as(salon.biz(), "business"))).andExpect(status().isForbidden());
        for (int i = 0; i < 2; i++) mvc.perform(delete(path).with(as("consumer-1", "consumer"))).andExpect(status().isNoContent());
        mvc.perform(put("/api/v1/consumer/favorites/salons/" + UUID.randomUUID()).with(as("consumer-1", "consumer")))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("salon_not_found"));
    }
}
