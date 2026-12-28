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
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Guests read only reviews Control has published, without the author's identity. */
@SpringBootTest
@AutoConfigureMockMvc
class PublicReviewApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private UUID column(String column, UUID booking) {
        return jdbc.sql("SELECT " + column + " FROM booking_request WHERE id = :i").param("i", booking).query(UUID.class).single();
    }

    @Test void onlyPublishedReviewsAreReadableAndTheAuthorStaysAnonymous() throws Exception {
        JobFlow flow = new JobFlow(mvc);
        JobFlow.Job job = flow.jobAtArrived(30);
        flow.finish(job);
        jdbc.sql("INSERT INTO user_profile(subject, display_name) VALUES (:s, 'алия Сериккызы')").param("s", job.client()).update();
        String reviewId = BookingApiTest.JSON.readTree(mvc.perform(post("/api/v1/booking-requests/" + job.id() + "/review")
                        .with(BookingApiTest.as(job.client(), "consumer")).contentType("application/json")
                        .content("{\"rating\":4,\"comment\":\"Аккуратно\",\"punctual\":true}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString()).get("id").asString();
        String service = "/api/v1/me/catalog/services/" + column("offer_id", job.id()) + "/reviews";
        String master = "/api/v1/me/catalog/masters/" + column("specialist_id", job.id()) + "/reviews";

        for (String path : new String[]{service, master}) {
            mvc.perform(get(path)).andExpect(status().isOk()).andExpect(jsonPath("$.total").value(0)).andExpect(jsonPath("$.items.length()").value(0));
        }
        mvc.perform(put("/api/v1/control/reviews/" + reviewId + "/publication").with(BookingApiTest.control())
                .contentType("application/json").content("{\"published\":true}")).andExpect(status().is2xxSuccessful());
        for (String path : new String[]{service, master}) {
            String text = mvc.perform(get(path)).andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1))
                    .andExpect(jsonPath("$.items[0].rating").value(4)).andExpect(jsonPath("$.items[0].comment").value("Аккуратно"))
                    .andExpect(jsonPath("$.items[0].punctual").value(true)).andExpect(jsonPath("$.items[0].authorInitial").value("А"))
                    .andExpect(jsonPath("$.hasMore").value(false)).andReturn().getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
            assertThat(text).doesNotContain(job.client()).doesNotContain("Сериккызы").doesNotContain(job.id().toString()).doesNotContain(reviewId);
            mvc.perform(get(path).param("page", "1").param("size", "1")).andExpect(jsonPath("$.items.length()").value(0)).andExpect(jsonPath("$.total").value(1));
            mvc.perform(get(path).param("size", "51")).andExpect(status().isBadRequest());
        }
        mvc.perform(get("/api/v1/me/catalog/services/" + UUID.randomUUID() + "/reviews")).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/me/catalog/masters/" + UUID.randomUUID() + "/reviews")).andExpect(status().isNotFound());
        jdbc.sql("UPDATE service_offer SET active = false WHERE id = :i").param("i", column("offer_id", job.id())).update();
        mvc.perform(get(service)).andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
    }
}
