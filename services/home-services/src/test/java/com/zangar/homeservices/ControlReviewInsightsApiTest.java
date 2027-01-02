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
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Review complaints (079), reply threads, rating analytics (080), moderation reason and the specialist profile (028). */
@SpringBootTest
@AutoConfigureMockMvc
class ControlReviewInsightsApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private UUID reviewedJob(JobFlow.Job[] holder, int day) throws Exception {
        JobFlow f = new JobFlow(mvc);
        JobFlow.Job j = f.jobAtArrived(day);
        f.finish(j);
        mvc.perform(post("/api/v1/booking-requests/" + j.id() + "/review").with(BookingApiTest.as(j.client(), "consumer"))
                .contentType("application/json").content("{\"rating\":2,\"comment\":\"Грубо\"}")).andExpect(status().isCreated());
        holder[0] = j;
        return jdbc.sql("SELECT id FROM review WHERE booking_id = :b").param("b", j.id()).query(UUID.class).single();
    }

    @Test void businessComplainsAndControlResolvesAndHidesTheReview() throws Exception {
        JobFlow.Job[] h = new JobFlow.Job[1];
        UUID review = reviewedJob(h, 20);
        mvc.perform(put("/api/v1/control/reviews/" + review + "/publication").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"published\":true,\"reason\":\"checked\"}")).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/control/reviews/" + review).with(BookingApiTest.control()))
                .andExpect(jsonPath("$.moderationHistory[0].reason").value("checked"));
        String tag = "Оскорбления-" + BookingApiTest.uid();
        String path = "/api/v1/partner/reviews/" + review + "/complaints";
        mvc.perform(post(path).with(BookingApiTest.as(h[0].business(), "business")).contentType("application/json").content("{\"reason\":\"nope\"}"))
                .andExpect(status().isBadRequest());
        mvc.perform(post(path).with(BookingApiTest.as("biz-other", "business")).contentType("application/json").content("{\"reason\":\"abusive\"}"))
                .andExpect(status().isForbidden());
        String id = BookingApiTest.JSON.readTree(mvc.perform(post(path).with(BookingApiTest.as(h[0].business(), "business"))
                .contentType("application/json").content("{\"reason\":\"abusive\",\"comment\":\"" + tag + "\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.priority").value("high")).andExpect(jsonPath("$.status").value("new"))
                .andExpect(jsonPath("$.number").value(org.hamcrest.Matchers.startsWith("C-"))).andReturn().getResponse().getContentAsString())
                .get("id").asString();
        mvc.perform(post(path).with(BookingApiTest.as(h[0].business(), "business")).contentType("application/json").content("{\"reason\":\"other\"}"))
                .andExpect(status().isConflict());

        mvc.perform(get("/api/v1/control/review-complaints").with(BookingApiTest.control()).param("status", "new").param("q", tag))
                .andExpect(status().isOk()).andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].rating").value(2))
                .andExpect(jsonPath("$.counts.created").isNumber());
        String decision = "/api/v1/control/review-complaints/" + id + "/decision";
        mvc.perform(post(decision).with(BookingApiTest.control()).contentType("application/json").content("{\"decision\":\"in_work\"}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("in_work"));
        mvc.perform(post(decision).with(BookingApiTest.control()).contentType("application/json").content("{\"decision\":\"resolved\"}"))
                .andExpect(status().isUnprocessableEntity());
        mvc.perform(post(decision).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"decision\":\"in_work\",\"hideReview\":true}")).andExpect(status().isUnprocessableEntity());
        mvc.perform(post(decision).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"decision\":\"resolved\",\"resolution\":\"Скрыт\",\"hideReview\":true}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("resolved")).andExpect(jsonPath("$.reviewPublished").value(false));
        mvc.perform(post(decision).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"decision\":\"rejected\",\"resolution\":\"x\"}")).andExpect(status().isConflict());
        assertThat(jdbc.sql("SELECT count(*) FROM review_moderation_event WHERE review_id = :r AND NOT published AND reason LIKE 'complaint C-%'")
                .param("r", review).query(Long.class).single()).isEqualTo(1);
        mvc.perform(post(decision.replace(id, UUID.randomUUID().toString())).with(BookingApiTest.control()).contentType("application/json")
                .content("{\"decision\":\"in_work\"}")).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/review-complaints").with(BookingApiTest.control()).param("status", "bogus")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/review-complaints").with(BookingApiTest.as("biz-1", "business"))).andExpect(status().isForbidden());
    }

    @Test void repliesFormAThreadAndAnalyticsCountPublishedReviewsOnly() throws Exception {
        JobFlow.Job[] h = new JobFlow.Job[1];
        UUID review = reviewedJob(h, 21);
        String replies = "/api/v1/control/reviews/" + review + "/replies";
        mvc.perform(post(replies).with(BookingApiTest.control()).contentType("application/json").content("{\"body\":\"Спасибо\"}"))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.authorRole").value("control"));
        mvc.perform(post(replies).with(BookingApiTest.control()).contentType("application/json").content("{\"body\":\"\"}")).andExpect(status().isBadRequest());
        mvc.perform(get(replies).with(BookingApiTest.control())).andExpect(jsonPath("$.length()").value(1));
        mvc.perform(get("/api/v1/control/reviews/" + UUID.randomUUID() + "/replies").with(BookingApiTest.control())).andExpect(status().isNotFound());

        mvc.perform(get("/api/v1/control/reviews/analytics").with(BookingApiTest.control()).param("minReviews", "1"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.distribution.length()").value(5)).andExpect(jsonPath("$.distribution[0].stars").value(5))
                .andExpect(jsonPath("$.moderation.pending").isNumber()).andExpect(jsonPath("$.bucket").value("day"));
        long before = BookingApiTest.JSON.readTree(mvc.perform(get("/api/v1/control/reviews/analytics").with(BookingApiTest.control())
                .param("minReviews", "1")).andReturn().getResponse().getContentAsString()).get("total").asLong();
        mvc.perform(put("/api/v1/control/reviews/" + review + "/publication").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"published\":true}")).andExpect(status().isNoContent());
        JsonNode after = BookingApiTest.JSON.readTree(mvc.perform(get("/api/v1/control/reviews/analytics").with(BookingApiTest.control())
                .param("minReviews", "1").param("top", "20")).andReturn().getResponse().getContentAsString());
        assertThat(after.get("total").asLong()).isEqualTo(before + 1);
        assertThat(after.get("negative").asLong()).isGreaterThanOrEqualTo(1);
        assertThat(after.get("timeline").size()).isGreaterThanOrEqualTo(1);
        mvc.perform(get("/api/v1/control/reviews/analytics").with(BookingApiTest.control()).param("minReviews", "0")).andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/reviews/analytics").with(BookingApiTest.control()).param("from", "2020-01-01T00:00:00Z"))
                .andExpect(status().isBadRequest());
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("offerId", UUID.randomUUID().toString()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));
        var company = jdbc.sql("SELECT o.partner_id, b.order_number FROM review r JOIN booking_request b ON b.id = r.booking_id "
                        + "JOIN service_offer o ON o.id = b.offer_id WHERE r.id = :r").param("r", review)
                .query((rs, n) -> new String[] {rs.getString(1), rs.getString(2)}).single();
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("partnerId", company[0]).param("q", company[1]))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].id").value(review.toString()));
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("partnerId", UUID.randomUUID().toString()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(0));

        // «Скрытые» are the ones a moderator decided against, not those still waiting
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("partnerId", company[0]).param("state", "published"))
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].state").value("published"))
                .andExpect(jsonPath("$[0].specialistName").isNotEmpty());
        mvc.perform(get("/api/v1/control/reviews/" + review).with(BookingApiTest.control())).andExpect(jsonPath("$.specialistName").isNotEmpty());
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("partnerId", company[0]).param("state", "hidden"))
                .andExpect(jsonPath("$.length()").value(0));
        mvc.perform(put("/api/v1/control/reviews/" + review + "/publication").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"published\":false,\"reason\":\"test\"}")).andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("partnerId", company[0]).param("state", "hidden"))
                .andExpect(jsonPath("$.length()").value(1)).andExpect(jsonPath("$[0].state").value("hidden"));
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("partnerId", company[0]).param("state", "pending"))
                .andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/control/reviews").with(BookingApiTest.control()).param("state", "deleted")).andExpect(status().isBadRequest());
    }

    @Test void specialistProfileShowsRealCountersAndEditsAreGuarded() throws Exception {
        JobFlow.Job[] h = new JobFlow.Job[1];
        reviewedJob(h, 22);
        UUID spec = jdbc.sql("SELECT specialist_id FROM booking_request WHERE id = :b").param("b", h[0].id()).query(UUID.class).single();
        mvc.perform(get("/api/v1/control/specialists/" + spec + "/profile").with(BookingApiTest.control())).andExpect(status().isOk())
                .andExpect(jsonPath("$.orders").value(1)).andExpect(jsonPath("$.completed").value(1)).andExpect(jsonPath("$.successPercent").value(100))
                .andExpect(jsonPath("$.lastActivityAt").isNotEmpty()).andExpect(jsonPath("$.documents.length()").value(0));
        mvc.perform(put("/api/v1/control/specialists/" + spec + "/profile").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"Ерлан Т.\",\"specialtyRu\":\"Электрик\",\"experienceYears\":7}")).andExpect(status().isOk())
                .andExpect(jsonPath("$.name").value("Ерлан Т.")).andExpect(jsonPath("$.experienceYears").value(7));
        mvc.perform(put("/api/v1/control/specialists/" + spec + "/profile").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"\"}")).andExpect(status().isBadRequest());
        mvc.perform(put("/api/v1/control/specialists/" + spec + "/active").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"active\":false}")).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(false));
        mvc.perform(put("/api/v1/control/specialists/" + spec + "/active").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"active\":true}")).andExpect(status().isOk()).andExpect(jsonPath("$.active").value(true));
        mvc.perform(get("/api/v1/control/specialists/" + UUID.randomUUID() + "/profile").with(BookingApiTest.control())).andExpect(status().isNotFound());
        mvc.perform(get("/api/v1/control/specialists/" + spec + "/profile").with(BookingApiTest.as("biz", "business"))).andExpect(status().isForbidden());
    }
}
