package com.zangar.homeservices;

import com.zangar.homeservices.account.application.AccountDeletionService;
import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.media.InMemoryPhotoStorage;
import com.zangar.homeservices.media.SyntheticImages;
import com.zangar.homeservices.verification.application.VerificationExpiry;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Import;
import org.springframework.context.annotation.Primary;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Verification requests end to end, with an in-memory storage double. Own database: it counts rows. */
@SpringBootTest
@AutoConfigureMockMvc
@Import(VerificationApiTest.Storage.class)
class VerificationApiTest extends IntegrationBase {
    private static final String CONTROL = "/api/v1/control/verifications";
    private static final String PARTNER = "/api/v1/partner/verifications";
    private static final String PRO = "/api/v1/pro/verifications";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("verification");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
        r.add("zangar.photos.provider", () -> "fake");
        r.add("zangar.verification.expiry-sweeper-enabled", () -> "false");
    }

    static final InMemoryPhotoStorage STORAGE = new InMemoryPhotoStorage();
    private static final byte[] PHOTO = SyntheticImages.jpeg(6);

    @TestConfiguration
    static class Storage {
        @Bean @Primary
        IdentityAdminClient identities() {
            return new IdentityAdminClient() {
                public List<Session> sessions(String userId) { return List.of(); }
                public void deleteSession(String userId, String sessionId) {}
                public List<Credential> credentials(String userId) { return List.of(); }
                public void deleteCredential(String userId, String credentialId) {}
                public void disableUser(String userId) {}
            };
        }

        @Bean
        InMemoryPhotoStorage photoStorage() {
            return STORAGE;
        }
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired VerificationExpiry expiry;
    @Autowired AccountDeletionService accounts;

    private record Company(String owner, String partner) {}

    private JsonNode call(RequestPostProcessor who, MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        request.with(who);
        if (body != null) request.contentType("application/json").content(body);
        var result = mvc.perform(request).andExpect(status().is(expected)).andReturn();
        String text = result.getResponse().getContentAsString();
        return BookingApiTest.JSON.readTree(text.isEmpty() ? "{}" : text);
    }

    private JsonNode control(MockHttpServletRequestBuilder request, String body, int expected) throws Exception {
        return call(BookingApiTest.control(), request, body, expected);
    }

    private Company company() throws Exception {
        String owner = "owner-" + UUID.randomUUID();
        control(post("/api/v1/control/partners"), "{\"name\":\"Co " + owner + "\",\"memberSubject\":\"" + owner + "\"}", 201);
        return new Company(owner, jdbc.sql("SELECT partner_id::text FROM partner_member WHERE subject = :s").param("s", owner)
                .query(String.class).single());
    }

    private String specialist(Company company, String subject) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO specialist(id, partner_id, name, subject) VALUES (:id, CAST(:p AS uuid), 'Aidar', :s)")
                .param("id", id).param("p", company.partner()).param("s", subject).update();
        return id.toString();
    }

    /** Creates, attaches one document and submits; returns the request id. */
    private String submitted(RequestPostProcessor who, String base, String type) throws Exception {
        String id = call(who, post(base), "{\"type\":\"" + type + "\"}", 201).at("/request/id").asString();
        call(who, post(base + "/" + id + "/submit"), null, 409);
        String document = upload(who, base, id);
        for (int i = 0; i < 2; i++) call(who, post(base + "/" + id + "/documents/" + document + "/confirm"), null, 200);
        call(who, post(base + "/" + id + "/submit"), null, 200);
        return id;
    }

    /** Issues an upload link and puts a photo carrying a location where it points; returns the document id. */
    private String upload(RequestPostProcessor who, String base, String id) throws Exception {
        String document = call(who, post(base + "/" + id + "/documents"),
                "{\"contentType\":\"image/jpeg\",\"sizeBytes\":" + PHOTO.length + "}", 201).get("documentId").asString();
        STORAGE.objects.put("verification/" + id + "/" + document, PHOTO);
        return document;
    }

    private JsonNode decide(String id, String action, String extra, int expected) throws Exception {
        int version = control(get(CONTROL + "/" + id), null, 200).at("/request/version").asInt();
        return control(post(CONTROL + "/" + id + "/decision"),
                "{\"action\":\"" + action + "\",\"version\":" + version + extra + "}", expected);
    }

    private boolean verified(String specialist) {
        return jdbc.sql("SELECT verified FROM specialist WHERE id = CAST(:id AS uuid)").param("id", specialist)
                .query(Boolean.class).single();
    }

    @Test
    void anIdentityDecisionMovesTheBadgeAndRevocationRemovesIt() throws Exception {
        Company c = company();
        String subject = "pro-" + UUID.randomUUID();
        String specialist = specialist(c, subject);
        var pro = BookingApiTest.as(subject, "pro");
        String id = submitted(pro, PRO, "IDENTITY");
        assertThat(verified(specialist)).isFalse();
        call(pro, post(PRO), "{\"type\":\"IDENTITY\"}", 409);
        call(pro, post(PRO), "{\"type\":\"LICENSE\"}", 400);

        assertThat(control(get(CONTROL + "?status=SUBMITTED&subjectType=specialist&q=aid"), null, 200).get("total").asInt()).isOne();
        decide(id, "APPROVE", "", 409);
        decide(id, "START", "", 200);
        control(post(CONTROL + "/" + id + "/decision"), "{\"action\":\"APPROVE\",\"version\":1}", 409);
        decide(id, "APPROVE", ",\"expiresAt\":\"2020-01-01T00:00:00Z\"", 400);
        JsonNode approved = decide(id, "APPROVE", "", 200);
        assertThat(approved.at("/request/status").asString()).isEqualTo("APPROVED");
        assertThat(approved.get("specialistVerified").asBoolean()).isTrue();
        assertThat(verified(specialist)).isTrue();

        decide(id, "REVOKE", "", 422);
        decide(id, "REVOKE", ",\"reason\":\"Document withdrawn\"", 200);
        assertThat(verified(specialist)).isFalse();
        JsonNode own = call(pro, get(PRO + "/" + id), null, 200);
        assertThat(own.at("/request/reason").asString()).isEqualTo("Document withdrawn");
        assertThat(own.at("/history/0/actorSubject").isNull()).isTrue();
        // Resubmission is a new request linked to the old one.
        assertThat(call(pro, post(PRO), "{\"type\":\"IDENTITY\"}", 201).at("/request/previousId").asString()).isEqualTo(id);
        assertThat(jdbc.sql("SELECT count(*) FROM security_event WHERE type LIKE 'verification_%' AND resource_id = :id")
                .param("id", id).query(Long.class).single()).isEqualTo(2);
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM verification_event").update()).hasMessageContaining("append-only");
    }

    @Test
    void rejectionNeedsAReasonAndAllowsOneAppealAndOneNotification() throws Exception {
        Company c = company();
        var owner = BookingApiTest.as(c.owner(), "business");
        jdbc.sql("INSERT INTO notification_device(id, subject, app, installation_id, token, locale) "
                + "VALUES (gen_random_uuid(), :s, 'business', gen_random_uuid(), :t, 'ru')")
                .param("s", c.owner()).param("t", "token-" + c.owner()).update();
        String id = submitted(owner, PARTNER, "BUSINESS_REGISTRATION");
        decide(id, "START", "", 200);
        decide(id, "REJECT", ",\"reason\":\"  \"", 422);
        decide(id, "REJECT", ",\"reason\":\"Unreadable copy\"", 200);
        assertThat(jdbc.sql("SELECT action FROM notification_outbox WHERE subject = :s").param("s", c.owner())
                .query(String.class).list()).containsExactly("verification_rejected");
        call(owner, post(PARTNER + "/" + id + "/appeal"), "{\"reason\":\"The copy is readable\"}", 200);
        decide(id, "START", "", 200);
        decide(id, "REJECT", ",\"reason\":\"Still unreadable\"", 200);
        call(owner, post(PARTNER + "/" + id + "/appeal"), "{\"reason\":\"Again\"}", 409);
        assertThat(control(get(CONTROL + "/" + id), null, 200).get("history").size()).isEqualTo(7);
    }

    @Test
    void anExpiredApprovalStopsShowingTheBadge() throws Exception {
        Company c = company();
        String subject = "pro-" + UUID.randomUUID();
        String specialist = specialist(c, subject);
        String id = submitted(BookingApiTest.as(subject, "pro"), PRO, "IDENTITY");
        decide(id, "START", "", 200);
        decide(id, "APPROVE", ",\"expiresAt\":\"2099-01-01T00:00:00Z\"", 200);
        assertThat(expiry.expireDue()).isZero();
        jdbc.sql("UPDATE verification_request SET expires_at = now() - interval '1 minute' WHERE id = CAST(:id AS uuid)")
                .param("id", id).update();
        assertThat(control(get(CONTROL + "/" + id), null, 200).at("/request/status").asString()).isEqualTo("EXPIRED");
        assertThat(expiry.expireDue()).isOne();
        assertThat(expiry.expireDue()).isZero();
        assertThat(verified(specialist)).isFalse();
    }

    @Test
    void othersSeeNothingAndDocumentOpeningIsAudited() throws Exception {
        Company c = company();
        var owner = BookingApiTest.as(c.owner(), "business");
        String draft = call(owner, post(PARTNER), "{\"type\":\"LICENSE\"}", 201).at("/request/id").asString();
        control(get(CONTROL + "/" + draft), null, 404);
        String document = call(owner, post(PARTNER + "/" + draft + "/documents"),
                "{\"contentType\":\"image/jpeg\",\"sizeBytes\":10}", 201).get("documentId").asString();
        call(owner, delete(PARTNER + "/" + draft + "/documents/" + document), null, 200);
        String id = submitted(owner, PARTNER, "BUSINESS_REGISTRATION");
        var other = BookingApiTest.as(company().owner(), "business");
        call(other, get(PARTNER + "/" + id), null, 404);
        String manager = "manager-" + UUID.randomUUID();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, CAST(:p AS uuid), 'MANAGER')")
                .param("s", manager).param("p", c.partner()).update();
        call(BookingApiTest.as(manager, "business"), get(PARTNER + "/" + id), null, 200);
        call(BookingApiTest.as(manager, "business"), post(PARTNER), "{\"type\":\"LICENSE\"}", 403);
        call(BookingApiTest.as("nobody", "consumer"), get(PARTNER), null, 403);
        call(BookingApiTest.as("nobody", "control"), get(CONTROL), null, 403);

        String file = control(get(CONTROL + "/" + id), null, 200).at("/documents/0/id").asString();
        assertThat(control(get(CONTROL + "/" + id + "/documents/" + file + "/view"), null, 200).get("url").asString())
                .startsWith("https://storage.test/view/verification/" + id + "/").endsWith(".clean");
        // Only the copy without metadata is left and served.
        String key = "verification/" + id + "/" + file;
        assertThat(STORAGE.objects).doesNotContainKey(key);
        assertThat(new String(STORAGE.objects.get(key + ".clean"), StandardCharsets.ISO_8859_1)).doesNotContain(SyntheticImages.SECRET);
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE action = 'verification.document_view' "
                + "AND resource_id = :id").param("id", file).query(Long.class).single()).isOne();
    }

    private void deleteAccount(String subject) {
        jdbc.sql("INSERT INTO account_deletion_request(subject, status, requested_at, scheduled_for) "
                + "VALUES (:s, 'pending', now() - interval '2 days', now() - interval '1 day')").param("s", subject).update();
        ReflectionTestUtils.invokeMethod(accounts, "executeDue");
        assertThat(jdbc.sql("SELECT status FROM account_deletion_request WHERE subject = :s").param("s", subject)
                .query(String.class).single()).isEqualTo("completed");
    }

    private long count(String sql, String value) {
        return jdbc.sql(sql).param("v", value).query(Long.class).single();
    }

    @Test
    void accountDeletionErasesThePersonsDocumentsAndKeepsAnonymousHistory() throws Exception {
        Company c = company();
        String subject = "pro-" + UUID.randomUUID();
        String specialist = specialist(c, subject);
        var pro = BookingApiTest.as(subject, "pro");
        String approved = submitted(pro, PRO, "IDENTITY");
        decide(approved, "START", "", 200);
        decide(approved, "APPROVE", "", 200);
        String rejected = submitted(pro, PRO, "QUALIFICATION");
        decide(rejected, "START", "", 200);
        decide(rejected, "REJECT", ",\"reason\":\"Name on the diploma differs\"", 200);
        // The person is no longer linked to the specialist record, so the existing flow may delete the account.
        jdbc.sql("UPDATE specialist SET subject = NULL WHERE subject = :s").param("s", subject).update();
        assertThat(STORAGE.objects.keySet()).anyMatch(k -> k.startsWith("verification/" + approved + "/"));

        // The upload link used once more after confirmation: that original must go too.
        STORAGE.objects.keySet().stream().filter(k -> k.startsWith("verification/" + approved + "/")).toList()
                .forEach(k -> STORAGE.objects.put(k.replace(".clean", ""), PHOTO));

        deleteAccount(subject);

        for (String id : List.of(approved, rejected)) {
            assertThat(STORAGE.objects.keySet()).noneMatch(k -> k.startsWith("verification/" + id + "/"));
            assertThat(count("SELECT count(*) FROM verification_document WHERE request_id = CAST(:v AS uuid)", id)).isZero();
            assertThat(count("SELECT count(*) FROM verification_request WHERE id = CAST(:v AS uuid) AND subject_name = 'erased' "
                    + "AND submitted_by = 'erased'", id)).isOne();
        }
        assertThat(count("SELECT count(*) FROM verification_event WHERE actor_subject = :v", subject)).isZero();
        assertThat(count("SELECT count(*) FROM verification_event WHERE request_id = CAST(:v AS uuid) AND reason IS NOT NULL", rejected))
                .isZero();
        assertThat(verified(specialist)).isFalse();
        JsonNode cancelled = control(get(CONTROL + "/" + approved), null, 200);
        assertThat(cancelled.at("/request/status").asString()).isEqualTo("CANCELLED");
        assertThat(cancelled.get("history").size()).isEqualTo(5);
        decide(approved, "REVOKE", ",\"reason\":\"x\"", 409);
        assertThatThrownBy(() -> jdbc.sql("UPDATE verification_event SET action = 'APPROVED'").update()).hasMessageContaining("append-only");
        assertThatThrownBy(() -> jdbc.sql("UPDATE verification_event SET reason = 'rewritten'").update()).hasMessageContaining("append-only");
    }

    @Test
    void aDepartedOwnersDraftIsErasedWhileSubmittedCompanyRecordsStay() throws Exception {
        Company c = company();
        var owner = BookingApiTest.as(c.owner(), "business");
        String submitted = submitted(owner, PARTNER, "BUSINESS_REGISTRATION");
        String draft = call(owner, post(PARTNER), "{\"type\":\"LICENSE\"}", 201).at("/request/id").asString();
        upload(owner, PARTNER, draft);
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, CAST(:p AS uuid), 'OWNER')")
                .param("s", "next-" + c.owner()).param("p", c.partner()).update();
        jdbc.sql("DELETE FROM partner_member WHERE subject = :s").param("s", c.owner()).update();

        deleteAccount(c.owner());

        assertThat(STORAGE.objects.keySet()).noneMatch(k -> k.startsWith("verification/" + draft + "/"))
                .anyMatch(k -> k.startsWith("verification/" + submitted + "/"));
        control(get(CONTROL + "/" + draft), null, 200);
        assertThat(control(get(CONTROL + "?status=CANCELLED&q=" + c.owner()), null, 200).get("total").asInt()).isZero();
        assertThat(control(get(CONTROL + "/" + submitted), null, 200).at("/request/status").asString()).isEqualTo("SUBMITTED");
        assertThat(count("SELECT count(*) FROM verification_request WHERE submitted_by = :v", c.owner())).isZero();
        assertThat(count("SELECT count(*) FROM verification_event WHERE actor_subject = :v", c.owner())).isZero();
    }
}
