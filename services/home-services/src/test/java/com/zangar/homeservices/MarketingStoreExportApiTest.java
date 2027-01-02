package com.zangar.homeservices;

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

@SpringBootTest
@AutoConfigureMockMvc
class MarketingStoreExportApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private static final String CONTENT = "/api/v1/control/marketing/content";

    private JsonNode call(MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        if (body != null) request.contentType("application/json").content(body);
        var response = mvc.perform(request.with(BookingApiTest.control())).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
        return BookingApiTest.JSON.readTree(response.getContentAsString());
    }

    private static String variant(String title) {
        return "{\"title\":\"" + title + "\",\"body\":\"Short line\\n\\nLong description of the service.\",\"keywords\":\"a,b\"}";
    }

    private String create(String name, String title) throws Exception {
        return call(post(CONTENT), "{\"type\":\"seo_aso\",\"name\":\"" + name + "\",\"variants\":{\"ru\":" + variant(title)
                + ",\"kk\":" + variant(title) + ",\"en\":" + variant(title) + "},\"services\":[\"home_services\"]}", 201)
                .get("id").asString();
    }

    @Test void checksLimitsAndClaimsAndExportsOnlyCleanApprovedItems() throws Exception {
        String clean = create("export-clean", "ZANGAR");
        String claim = create("export-claim", "Лучшие мастера города и бесплатно {БРЕНД}");
        JsonNode check = call(get(CONTENT + "/" + claim + "/check?target=google_play"), null, 200);
        assertThat(check.get("ok").asBoolean()).isFalse();
        assertThat(check.toString()).contains("too_long", "forbidden_claim", "Лучшие", "бесплатно", "placeholder_left");
        assertThat(call(get(CONTENT + "/" + clean + "/check?target=app_store"), null, 200).get("ok").asBoolean()).isTrue();
        call(get(CONTENT + "/" + clean + "/check?target=website"), null, 400);

        // Approval itself is covered by the content library tests.
        jdbc.sql("UPDATE mkt_content_item SET status = 'approved', submitted_by = 'a', decided_by = 'b', decided_at = current_timestamp WHERE id IN (:a::uuid, :b::uuid)")
                .param("a", clean).param("b", claim).update();
        JsonNode export = call(get(CONTENT + "/export?target=google_play&city=almaty&vertical=home_services"), null, 200);
        assertThat(export.get("externallyPublished").asBoolean()).isFalse();
        assertThat(export.get("verticalEnabled").asBoolean()).isTrue();
        assertThat(export.get("items").toString()).contains("export-clean", "Short line", "Long description").doesNotContain("export-claim");
        assertThat(export.get("skipped").toString()).contains("export-claim");
        assertThat(call(get(CONTENT + "/export?target=google_play&vertical=beauty"), null, 200).toString())
                .doesNotContain("export-clean");
        call(get(CONTENT + "/export?target=google_play&city=nowhere"), null, 400);
    }
}
