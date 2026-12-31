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
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

@SpringBootTest(properties = "zangar.marketing-links.base-url=https://go.example.invalid/")
@AutoConfigureMockMvc
class MarketingDeepLinkApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String LINKS = "/api/v1/control/marketing/deep-links";

    private JsonNode call(MockHttpServletRequestBuilder request, String body, boolean operator, int expected) throws Exception {
        if (body != null) request.contentType("application/json").content(body);
        if (operator) request.with(BookingApiTest.control());
        var response = mvc.perform(request).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
        return response.getContentAsString().isBlank() ? null : BookingApiTest.JSON.readTree(response.getContentAsString());
    }

    private static String body(String code, String vertical) {
        return "{\"code\":\"" + code + "\",\"target\":\"home\",\"vertical\":\"" + vertical
                + "\",\"utmSource\":\"flyer\",\"utmMedium\":\"qr\",\"utmCampaign\":\"spring\"}";
    }

    @Test void anonymousResolveAndCountersFollowTheFlagTheVerticalAndDeactivation() throws Exception {
        String code = "l-" + UUID.randomUUID().toString().substring(0, 8);
        JsonNode created = call(post(LINKS), body(code, "home_services"), true, 201);
        assertThat(created.get("url").asString()).isEqualTo(
                "https://go.example.invalid/l/" + code + "?utm_source=flyer&utm_medium=qr&utm_campaign=spring");
        assertThat(call(post(LINKS), body(code, "home_services"), true, 409).get("code").asString()).isEqualTo("code_taken");
        call(get("/api/v1/links/" + code), null, false, 404);

        call(put("/api/v1/control/marketing/flags/marketing.deep_links"), "{\"enabled\":true}", true, 200);
        assertThat(call(get("/api/v1/links/" + code), null, false, 200).get("utm").get("source").asString()).isEqualTo("flyer");
        String event = "{\"kind\":\"open\",\"platform\":\"android\"}";
        call(post("/api/v1/links/" + code + "/events"), event, false, 204);
        call(post("/api/v1/links/" + code + "/events"), event, false, 204);
        call(post("/api/v1/links/" + code + "/events"), "{\"kind\":\"click\",\"platform\":\"android\"}", false, 400);
        for (JsonNode item : call(get(LINKS), null, true, 200).get("items")) {
            if (item.get("link").get("code").asString().equals(code)) {
                assertThat(item.get("counts").get("opens").asLong()).isEqualTo(2);
            }
        }

        // A link into a vertical that is switched off leads nowhere.
        boolean beauty = jdbc.sql("SELECT enabled FROM vertical WHERE code = 'beauty'").query(Boolean.class).single();
        assertThat(beauty).isFalse();
        call(post(LINKS), body(code + "-b", "beauty"), true, 201);
        call(get("/api/v1/links/" + code + "-b"), null, false, 404);

        call(post(LINKS + "/" + code + "/deactivate"), null, true, 204);
        call(get("/api/v1/links/" + code), null, false, 404);
        call(put("/api/v1/control/marketing/flags/marketing.deep_links"), "{\"enabled\":false}", true, 200);
        call(get(LINKS), null, false, 401);
    }
}
