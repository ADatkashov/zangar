package com.zangar.beauty;

import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.startsWith;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.beauty.media.domain.PhotoStorage;
import java.time.Instant;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** Catalog media: presigned two-step uploads, soft-hide galleries, specialist photos and partner logos. */
@SpringBootTest
@AutoConfigureMockMvc
class MediaApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); r.add("zangar.photos.provider", () -> "fake"); }

    static final Set<String> STORED = ConcurrentHashMap.newKeySet();
    private static final UUID BARBER_CATEGORY = UUID.fromString("00000000-0000-4000-8000-000000000101");
    private static final ObjectMapper JSON = new ObjectMapper();

    @TestConfiguration
    static class Fake {
        @Bean PhotoStorage fakeStorage() {
            return new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long sizeBytes) {
                    return new UploadTarget("https://storage.test/put/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public UploadTarget viewUrl(String key) {
                    return new UploadTarget("https://storage.test/view/" + key, Instant.parse("2030-01-01T00:00:00Z"));
                }
                @Override public boolean exists(String key, long sizeBytes) { return STORED.contains(key); }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;

    private record Scenario(String bizA, String bizB, String partnerAId, String specialistId, String serviceId) {}

    @BeforeEach
    void cleanup() {
        STORED.clear();
        jdbc.sql("DELETE FROM user_notification_state").update();
        jdbc.sql("DELETE FROM review").update();
        jdbc.sql("DELETE FROM completion_confirmation").update();
        jdbc.sql("DELETE FROM appointment_event").update();
        jdbc.sql("DELETE FROM appointment_request").update();
        jdbc.sql("DELETE FROM specialist_time_off").update();
        jdbc.sql("DELETE FROM service_offer_image").update();
        jdbc.sql("DELETE FROM service_offer").update();
        jdbc.sql("DELETE FROM partner_schedule").update();
        jdbc.sql("DELETE FROM specialist").update();
        jdbc.sql("DELETE FROM partner_member").update();
        jdbc.sql("DELETE FROM partner").update();
    }

    private static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    private static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private JsonNode body(MvcResult result) throws Exception {
        return JSON.readTree(result.getResponse().getContentAsString());
    }

    private String createPartner(String name, String subject) throws Exception {
        return body(mvc.perform(post("/api/v1/control/partners").with(control()).contentType("application/json")
                        .content("{\"name\":\"" + name + "\",\"city\":\"almaty\",\"memberSubject\":\"" + subject + "\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
    }

    private Scenario scenario() throws Exception {
        String bizA = "biz-a-" + UUID.randomUUID();
        String bizB = "biz-b-" + UUID.randomUUID();
        String partnerAId = createPartner("A Salon", bizA);
        createPartner("B Salon", bizB);
        String specialistId = body(mvc.perform(post("/api/v1/partner/specialists").with(as(bizA, "business"))
                        .contentType("application/json").content("{\"name\":\"Ada\"}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        String serviceId = body(mvc.perform(post("/api/v1/partner/services").with(as(bizA, "business"))
                        .contentType("application/json")
                        .content("{\"categoryId\":\"" + BARBER_CATEGORY + "\",\"titleRu\":\"Haircut\",\"priceType\":\"fixed\","
                                + "\"priceFromTenge\":5000,\"durationMinutes\":60,\"active\":true}"))
                .andExpect(status().isCreated()).andReturn()).get("id").asString();
        return new Scenario(bizA, bizB, partnerAId, specialistId, serviceId);
    }

    private String prepare(String subject, String url) throws Exception {
        return body(mvc.perform(post(url).with(as(subject, "business"))
                        .contentType("application/json").content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":1024}"))
                .andExpect(status().isOk()).andReturn()).get("revision").asString();
    }

    private void confirm(String subject, String url, String base, String revision) throws Exception {
        STORED.add(base + "/" + revision);
        mvc.perform(post(url).with(as(subject, "business"))
                        .contentType("application/json")
                        .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":1024,\"revision\":\"" + revision + "\"}"))
                .andExpect(status().isNoContent());
    }

    @Test
    void galleryConfirmPublishesSignedUrlAndSoftHideHidesIt() throws Exception {
        Scenario s = scenario();
        String base = "catalog/services/" + s.serviceId();
        String notStoredRevision = prepare(s.bizA(), "/api/v1/partner/services/" + s.serviceId() + "/gallery");
        mvc.perform(post("/api/v1/partner/services/" + s.serviceId() + "/gallery/confirm").with(as(s.bizA(), "business"))
                        .contentType("application/json")
                        .content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":1024,\"revision\":\"" + notStoredRevision + "\"}"))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("not_uploaded"));

        String revision = prepare(s.bizA(), "/api/v1/partner/services/" + s.serviceId() + "/gallery");
        confirm(s.bizA(), "/api/v1/partner/services/" + s.serviceId() + "/gallery/confirm", base, revision);
        confirm(s.bizA(), "/api/v1/partner/services/" + s.serviceId() + "/gallery/confirm", base, revision);

        String imageId = body(mvc.perform(get("/api/v1/partner/services/" + s.serviceId() + "/gallery").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].url").value(startsWith("https://storage.test/view/" + base + "/")))
                .andReturn()).get(0).get("id").asString();
        mvc.perform(get("/api/v1/catalog/services/" + s.serviceId()).with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.imageUrl").value(startsWith("https://storage.test/view/" + base + "/")));

        mvc.perform(delete("/api/v1/partner/services/" + s.serviceId() + "/gallery/" + imageId).with(as(s.bizA(), "business")))
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/catalog/services/" + s.serviceId()).with(as("consumer-1", "consumer")))
                .andExpect(status().isOk()).andExpect(content().string(not(containsString("storage.test"))));
    }

    @Test
    void specialistPhotoAndPartnerLogoBecomeSignedUrls() throws Exception {
        Scenario s = scenario();
        String specialistBase = "catalog/specialists/" + s.specialistId();
        String specialistRevision = prepare(s.bizA(), "/api/v1/partner/specialists/" + s.specialistId() + "/photo");
        confirm(s.bizA(), "/api/v1/partner/specialists/" + s.specialistId() + "/photo/confirm", specialistBase, specialistRevision);
        mvc.perform(get("/api/v1/partner/specialists").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].photoUrl").value(startsWith("https://storage.test/view/" + specialistBase + "/")));

        String logoBase = "catalog/partners/" + s.partnerAId();
        String logoRevision = prepare(s.bizA(), "/api/v1/partner/logo");
        confirm(s.bizA(), "/api/v1/partner/logo/confirm", logoBase, logoRevision);
        mvc.perform(get("/api/v1/partner/me").with(as(s.bizA(), "business")))
                .andExpect(status().isOk()).andExpect(jsonPath("$.logoUrl").value(startsWith("https://storage.test/view/" + logoBase + "/")));
    }

    @Test
    void crossTenantMediaIsRejected() throws Exception {
        Scenario s = scenario();
        mvc.perform(post("/api/v1/partner/services/" + s.serviceId() + "/gallery").with(as(s.bizB(), "business"))
                        .contentType("application/json").content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":1024}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("service_not_found"));
        mvc.perform(post("/api/v1/partner/specialists/" + s.specialistId() + "/photo/confirm").with(as(s.bizB(), "business"))
                        .contentType("application/json").content("{\"contentType\":\"image/jpeg\",\"sizeBytes\":1024,\"revision\":\"abcdef012345\"}"))
                .andExpect(status().isNotFound()).andExpect(jsonPath("$.code").value("specialist_not_found"));
    }
}
