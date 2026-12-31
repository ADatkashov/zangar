package com.zangar.homeservices;

import com.zangar.homeservices.media.domain.PhotoStorage;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import javax.imageio.ImageIO;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
class BusinessOnboardingApiTest extends IntegrationBase {
    private static final String APP = "/api/v1/business-onboarding";
    private static final String CONTROL = "/api/v1/control/business-applications";
    private static final String JSON = "application/json";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.photos.provider", () -> "fake");
        r.add("zangar.business.policy.version", () -> "fixture-1");
        r.add("zangar.business.policy.terms-url", () -> "https://fixture.test/terms");
        r.add("zangar.business.policy.privacy-url", () -> "https://fixture.test/privacy");
    }

    @TestConfiguration
    static class StorageStub {
        @Bean PhotoStorage logoStorage() {
            return new PhotoStorage() {
                @Override public UploadTarget prepareUpload(String key, String contentType, long size) {
                    throw new AssertionError("Company logos must not expose a writable URL");
                }
                @Override public boolean exists(String key, long size) { return true; }
                @Override public void putImage(String key, String contentType, byte[] bytes) {
                    assertThat(key).startsWith("business-logos/");
                    assertThat(contentType).isEqualTo("image/png");
                }
                @Override public void deleteImage(String key) { assertThat(key).startsWith("business-logos/"); }
                @Override public UploadTarget viewUrl(String key) {
                    return new UploadTarget("https://storage.test/" + key, Instant.now().plusSeconds(50));
                }
            };
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @MockitoBean JwtDecoder jwtDecoder;

    @Test
    void verifiedApplicantRemainsUnprivilegedUntilAtomicActivation() throws Exception {
        String applicant = token("zangar-business", List.of("consumer"), "zangar-api");
        String second = token("zangar-business", List.of("consumer"), "zangar-api");
        String wrongClient = token("zangar-client", List.of("consumer"), "zangar-api");
        String badAudience = token("zangar-control", List.of("control"), "zangar-api");
        // The reviewer is the bootstrap operator: deciding applications needs PARTNERS_MANAGE (ADR-016).
        String control = token("ctl", "zangar-control", List.of("control"), "zangar-api", "zangar-control-api");

        mvc.perform(get(APP)).andExpect(status().isUnauthorized());
        mvc.perform(get(APP).header("Authorization", wrongClient)).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/partner/services").header("Authorization", applicant)).andExpect(status().isForbidden());
        mvc.perform(get(CONTROL).header("Authorization", applicant)).andExpect(status().isForbidden());
        mvc.perform(get(CONTROL).header("Authorization", badAudience)).andExpect(status().isForbidden());
        mvc.perform(get(CONTROL).header("Authorization", control).param("size", "101"))
                .andExpect(status().isBadRequest());

        fillDraft(applicant);
        mvc.perform(get(APP).header("Authorization", second)).andExpect(jsonPath("$.representative").doesNotExist());
        mvc.perform(put(APP + "/logo").header("Authorization", applicant).contentType("image/png").content("wrong"))
                .andExpect(status().isBadRequest());
        var png = new ByteArrayOutputStream();
        ImageIO.write(new BufferedImage(16, 16, BufferedImage.TYPE_INT_ARGB), "png", png);
        mvc.perform(put(APP + "/logo").header("Authorization", applicant).contentType("image/png").content(png.toByteArray()))
                .andExpect(status().isOk()).andExpect(jsonPath("$.hasLogo").value(true));
        mvc.perform(get(APP + "/logo").header("Authorization", second)).andExpect(status().isNotFound());

        String key = UUID.randomUUID().toString();
        JsonNode first = submit(applicant, key);
        assertThat(submit(applicant, key).get("submittedAt")).isEqualTo(first.get("submittedAt"));
        String id = first.get("id").asString();
        String submissionId = first.get("submissionId").asString();
        mvc.perform(get(CONTROL).header("Authorization", control).param("page", "0").param("size", "1"))
                .andExpect(status().isOk()).andExpect(jsonPath("$[0].status").value("SUBMITTED"));
        mvc.perform(post(CONTROL + "/" + id + "/decision").header("Authorization", applicant)
                .contentType(JSON).content(decision("APPROVE", submissionId, true))).andExpect(status().isForbidden());
        decide(control, id, decision("START", submissionId, false), "UNDER_REVIEW");
        decide(control, id, """
                {"action":"REJECT","submissionId":"%s","reason":"Address missing verification",
                 "corrections":["Confirm the actual address"]}
                """.formatted(submissionId), "REJECTED");
        mvc.perform(get(APP).header("Authorization", applicant))
                .andExpect(jsonPath("$.corrections[0]").value("Confirm the actual address"));
        mvc.perform(post(APP + "/edit").header("Authorization", applicant))
                .andExpect(status().isOk()).andExpect(jsonPath("$.profile.address").value("Fixture street"));
        mvc.perform(delete(APP + "/logo").header("Authorization", applicant))
                .andExpect(status().isOk()).andExpect(jsonPath("$.hasLogo").value(false));
        String newSubmissionId = submit(applicant, UUID.randomUUID().toString()).get("submissionId").asString();
        decide(control, id, decision("START", newSubmissionId, false), "UNDER_REVIEW");
        mvc.perform(post(CONTROL + "/" + id + "/decision").header("Authorization", control)
                .contentType(JSON).content(decision("APPROVE", submissionId, true)))
                .andExpect(status().isConflict());
        mvc.perform(post(CONTROL + "/" + id + "/decision").header("Authorization", control)
                .contentType(JSON).content(decision("APPROVE", newSubmissionId, false))).andExpect(status().isBadRequest());
        decide(control, id, decision("APPROVE", newSubmissionId, true), "ACTIVE");
        mvc.perform(get("/api/v1/partner/services").header("Authorization", applicant)).andExpect(status().isOk());
        mvc.perform(get("/api/v1/partner/services").header("Authorization", second)).andExpect(status().isForbidden());
        mvc.perform(get(CONTROL + "/" + id + "/history").header("Authorization", control))
                .andExpect(jsonPath("$[2].reason").value("Address missing verification"))
                .andExpect(jsonPath("$[6].status").value("APPROVED"))
                .andExpect(jsonPath("$[7].status").value("ACTIVE"));
        assertThat(jdbc.sql("SELECT count(*) FROM business_application_event WHERE application_id = :id")
                .param("id", UUID.fromString(id)).query(Integer.class).single()).isEqualTo(8);
        // Every accepted decision is in the operator audit log; refused ones leave no record.
        assertThat(jdbc.sql("SELECT action FROM control_configuration_event WHERE resource_id = :id ORDER BY id")
                .param("id", id).query(String.class).list()).containsExactly("business_application.start",
                        "business_application.reject", "business_application.start", "business_application.approve");
    }

    private void fillDraft(String applicant) throws Exception {
        save(applicant, "representative", """
                {"firstName":"Dev","lastName":"Applicant","policyVersion":"fixture-1"}
                """);
        save(applicant, "company", """
                {"legalForm":"LLP","registrationNumber":"%s","officialName":"Fixture company","sector":"home-services"}
                """.formatted(registrationNumber()));
        save(applicant, "profile", """
                {"tradeName":"Fixture company","description":"Household services","city":"almaty",
                 "address":"Fixture street","phone":"+77010000000"}
                """);
    }

    private void save(String token, String section, String json) throws Exception {
        mvc.perform(put(APP + "/" + section).header("Authorization", token).contentType(JSON).content(json))
                .andExpect(status().isOk());
    }

    private JsonNode submit(String token, String key) throws Exception {
        MvcResult result = mvc.perform(post(APP + "/submit").header("Authorization", token).header("Idempotency-Key", key))
                .andExpect(status().isOk()).andExpect(jsonPath("$.status").value("SUBMITTED")).andReturn();
        return BookingApiTest.JSON.readTree(result.getResponse().getContentAsString());
    }

    private void decide(String token, String id, String json, String state) throws Exception {
        var result = mvc.perform(post(CONTROL + "/" + id + "/decision").header("Authorization", token).contentType(JSON).content(json));
        var response = result.andReturn().getResponse();
        if (response.getStatus() != 200) {
            var problem = BookingApiTest.JSON.readTree(response.getContentAsString());
            throw new AssertionError("Expected " + state + " but got " + response.getStatus() + " " + problem.path("code").asString(),
                    result.andReturn().getResolvedException());
        }
        result.andExpect(jsonPath("$.status").value(state));
    }

    private static String registrationNumber() {
        long digits = java.util.concurrent.ThreadLocalRandom.current().nextLong(10_000_000_000L, 100_000_000_000L);
        while (true) {
            String number = Long.toString(digits);
            int checksum = 0;
            for (int i = 0; i < 11; i++) checksum += (number.charAt(i) - '0') * (i + 1);
            if (checksum % 11 < 10) return number + checksum % 11;
            digits--;
        }
    }

    private static String decision(String action, String at, boolean verified) {
        return """
                {"action":"%s","submissionId":"%s","authorityVerified":%b}
                """.formatted(action, at, verified);
    }

    private String token(String client, List<String> roles, String... audiences) {
        return token(UUID.randomUUID().toString(), client, roles, audiences);
    }

    private String token(String subject, String client, List<String> roles, String... audiences) {
        String value = UUID.randomUUID().toString();
        Jwt token = Jwt.withTokenValue(value).header("alg", "RS256").subject(subject)
                .audience(List.of(audiences)).claim("azp", client).claim("roles", roles)
                .issuedAt(Instant.now()).expiresAt(Instant.now().plusSeconds(300)).build();
        when(jwtDecoder.decode(value)).thenReturn(token);
        return "Bearer " + value;
    }
}
