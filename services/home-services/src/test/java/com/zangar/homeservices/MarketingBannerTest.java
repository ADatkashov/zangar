package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import java.time.OffsetDateTime;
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

/** Banner schedule window and campaign link: a linked banner is shown only while its campaign is ACTIVE and inside its window. */
@SpringBootTest
@AutoConfigureMockMvc
class MarketingBannerTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String MKT = "/api/v1/control/marketing";

    private JsonNode body(MvcResult r) throws Exception { return BookingApiTest.JSON.readTree(r.getResponse().getContentAsString()); }

    private UUID campaign(String channel) throws Exception {
        OffsetDateTime now = OffsetDateTime.now();
        JsonNode c = body(mvc.perform(post(MKT + "/campaigns").with(BookingApiTest.control()).contentType("application/json").content(
                "{\"name\":\"Banner link\",\"objective\":\"awareness\",\"channel\":\"" + channel + "\",\"startsAt\":\"" + now.plusMinutes(5)
                        + "\",\"endsAt\":\"" + now.plusDays(2) + "\"}")).andExpect(status().isCreated()).andReturn());
        return UUID.fromString(c.get("id").asText());
    }

    private void activate(UUID id) throws Exception {
        mvc.perform(post(MKT + "/campaigns/" + id + "/submit").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(post(MKT + "/campaigns/" + id + "/approve").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(post(MKT + "/campaigns/" + id + "/actions/schedule").with(BookingApiTest.control())).andExpect(status().isOk());
        mvc.perform(post(MKT + "/campaigns/" + id + "/actions/launch").with(BookingApiTest.control())).andExpect(status().isOk());
    }

    private String json(String extra) {
        return "{\"titleRu\":\"Т\",\"titleKk\":\"Т\",\"titleEn\":\"T\",\"ctaRu\":\"О\",\"ctaKk\":\"О\",\"ctaEn\":\"O\",\"actionType\":\"catalog\",\"sortOrder\":1" + extra + "}";
    }

    private String createBanner(String extra, int expected) throws Exception {
        MvcResult r = mvc.perform(post("/api/v1/control/banners").with(BookingApiTest.control()).contentType("application/json").content(json(extra)))
                .andExpect(status().is(expected)).andReturn();
        return expected == 201 ? body(r).get("id").asText() : null;
    }

    private boolean shown(String bannerId) throws Exception {
        JsonNode home = body(mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as("bn-" + BookingApiTest.uid(), "consumer"))).andExpect(status().isOk()).andReturn());
        for (JsonNode b : home.get("banners")) {
            if (bannerId.equals(b.get("id").asText())) return true;
        }
        return false;
    }

    @Test
    void linkedBannerFollowsTheCampaignAndTheWindow() throws Exception {
        UUID camp = campaign("in_app_banner");
        String id = createBanner(",\"campaignId\":\"" + camp + "\"", 201);
        try {
            assertThat(shown(id)).isFalse();                 // campaign still DRAFT
            activate(camp);
            assertThat(shown(id)).isTrue();                  // campaign ACTIVE
            JsonNode home = body(mvc.perform(get("/api/v1/me/home").with(BookingApiTest.as("bn-" + BookingApiTest.uid(), "consumer"))).andReturn());
            boolean attributed = false;
            for (JsonNode b : home.get("banners")) {
                if (id.equals(b.get("id").asText())) attributed = camp.toString().equals(b.get("campaignId").asText());
            }
            assertThat(attributed).isTrue();
            mvc.perform(post(MKT + "/campaigns/" + camp + "/actions/pause").with(BookingApiTest.control())).andExpect(status().isOk());
            assertThat(shown(id)).isFalse();                 // paused campaign hides the banner
            mvc.perform(post(MKT + "/campaigns/" + camp + "/actions/resume").with(BookingApiTest.control())).andExpect(status().isOk());
            assertThat(shown(id)).isTrue();
            // window: not yet started, then already ended
            OffsetDateTime now = OffsetDateTime.now();
            mvc.perform(put("/api/v1/control/banners/" + id).with(BookingApiTest.control()).contentType("application/json")
                    .content(json(",\"campaignId\":\"" + camp + "\",\"startsAt\":\"" + now.plusHours(1) + "\",\"endsAt\":\"" + now.plusHours(2) + "\"")))
                    .andExpect(status().isOk());
            assertThat(shown(id)).isFalse();
            mvc.perform(put("/api/v1/control/banners/" + id).with(BookingApiTest.control()).contentType("application/json")
                    .content(json(",\"startsAt\":\"" + now.minusHours(2) + "\",\"endsAt\":\"" + now.minusHours(1) + "\"")))
                    .andExpect(status().isOk());
            assertThat(shown(id)).isFalse();
            mvc.perform(put("/api/v1/control/banners/" + id).with(BookingApiTest.control()).contentType("application/json")
                    .content(json(",\"startsAt\":\"" + now.minusHours(1) + "\",\"endsAt\":\"" + now.plusHours(1) + "\"")))
                    .andExpect(status().isOk());
            assertThat(shown(id)).isTrue();                  // unlinked, inside the window
        } finally {
            jdbc.sql("DELETE FROM home_banner WHERE id = CAST(:id AS uuid)").param("id", id).update();
        }
    }

    @Test
    void invalidLinksAndWindowsAreRefused() throws Exception {
        UUID wrongChannel = campaign("push");
        createBanner(",\"campaignId\":\"" + wrongChannel + "\"", 422);
        createBanner(",\"campaignId\":\"" + UUID.randomUUID() + "\"", 422);
        OffsetDateTime now = OffsetDateTime.now();
        createBanner(",\"startsAt\":\"" + now.plusHours(2) + "\",\"endsAt\":\"" + now.plusHours(1) + "\"", 422);
    }
}
