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
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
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
        // Nothing in the product unlinks a specialist; done by hand here to reach the erasure step (see TRUST_PLATFORM.md).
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

    @Test
    void nobodyDecidesARequestTheyHadAHandIn() throws Exception {
        Company c = company();
        var owner = BookingApiTest.as(c.owner(), "business");
        String id = submitted(owner, PARTNER, "LICENSE");
        String operator = jdbc.sql("SELECT 'op-' || gen_random_uuid()").query(String.class).single();
        int version = control(get(CONTROL + "/" + id), null, 200).at("/request/version").asInt();
        String start = "{\"action\":\"START\",\"version\":" + version + "}";
        // The same subject as operator: first as another owner of the company, then only as an uploader.
        jdbc.sql("INSERT INTO control_operator(subject, display_name, role, invited_by) VALUES (:s, 'Reviewer', 'super_admin', 'test')").param("s", operator).update();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, CAST(:p AS uuid), 'OWNER')")
                .param("s", operator).param("p", c.partner()).update();
        var reviewer = jwt().jwt(j -> j.subject(operator).audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
        assertThat(call(reviewer, post(CONTROL + "/" + id + "/decision"), start, 403).get("code").asString()).isEqualTo("self_review");
        jdbc.sql("UPDATE partner_member SET role = 'MANAGER' WHERE subject = :s").param("s", operator).update();
        jdbc.sql("UPDATE verification_document SET uploaded_by = :s WHERE request_id = CAST(:id AS uuid)")
                .param("s", operator).param("id", id).update();
        call(reviewer, post(CONTROL + "/" + id + "/decision"), start, 403);
        jdbc.sql("UPDATE verification_document SET uploaded_by = 'x' WHERE request_id = CAST(:id AS uuid)").param("id", id).update();
        call(reviewer, post(CONTROL + "/" + id + "/decision"), start, 200);
    }

    @Test
    void oneExpiryThatCannotBeWrittenHoldsUpNoOtherAndRecordsNothing() throws Exception {
        Company c = company();
        String first = "pro-" + UUID.randomUUID();
        String second = "pro-" + UUID.randomUUID();
        String stuck = specialist(c, first);
        String fine = specialist(c, second);
        String a = approved(BookingApiTest.as(first, "pro"), ",\"expiresAt\":\"2099-01-01T00:00:00Z\"");
        String b = approved(BookingApiTest.as(second, "pro"), ",\"expiresAt\":\"2099-01-01T00:00:00Z\"");
        jdbc.sql("UPDATE verification_request SET expires_at = now() - interval '2 minutes' WHERE id = CAST(:id AS uuid)")
                .param("id", a).update();
        jdbc.sql("UPDATE verification_request SET expires_at = now() - interval '1 minute' WHERE id = CAST(:id AS uuid)")
                .param("id", b).update();
        // Stands in for the fence of a moved city.
        jdbc.sql("CREATE FUNCTION test_fence() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN "
                + "IF OLD.id = '" + stuck + "' THEN RAISE EXCEPTION 'fenced' USING ERRCODE = 'ZR001'; END IF; RETURN NEW; END $$").update();
        jdbc.sql("CREATE TRIGGER test_fence BEFORE UPDATE ON specialist FOR EACH ROW EXECUTE FUNCTION test_fence()").update();
        try {
            expiry.expireDue();
        } finally {
            jdbc.sql("DROP TRIGGER test_fence ON specialist").update();
            jdbc.sql("DROP FUNCTION test_fence()").update();
        }
        assertThat(verified(fine)).isFalse();
        assertThat(verified(stuck)).isTrue();
        assertThat(count("SELECT count(*) FROM verification_event WHERE action = 'EXPIRED' AND request_id = CAST(:v AS uuid)", a)).isZero();
        assertThat(count("SELECT count(*) FROM verification_event WHERE action = 'EXPIRED' AND request_id = CAST(:v AS uuid)", b)).isOne();
        expiry.expireDue();
        assertThat(verified(stuck)).isFalse();
    }

    @Test
    void aLapsedApprovalIsExpiredByTheNextActionWithoutWaitingForTheSweep() throws Exception {
        Company c = company();
        String subject = "pro-" + UUID.randomUUID();
        String specialist = specialist(c, subject);
        var pro = BookingApiTest.as(subject, "pro");
        String id = approved(pro, ",\"expiresAt\":\"2099-01-01T00:00:00Z\"");
        String lapse = "UPDATE verification_request SET expires_at = now() - interval '1 minute' WHERE id = CAST(:id AS uuid)";
        jdbc.sql(lapse).param("id", id).update();
        decide(id, "REVOKE", ",\"reason\":\"x\"", 409);
        assertThat(verified(specialist)).isFalse();
        assertThat(control(get(CONTROL + "/" + id), null, 200).at("/request/status").asString()).isEqualTo("EXPIRED");

        String next = approved(pro, ",\"expiresAt\":\"2099-01-01T00:00:00Z\"");
        jdbc.sql(lapse).param("id", next).update();
        call(pro, post(PRO), "{\"type\":\"IDENTITY\"}", 201);
        assertThat(verified(specialist)).isFalse();
    }

    @Test
    void uploadsThatWereNeverConfirmedAndRewrittenOriginalsAreRemoved() throws Exception {
        Company c = company();
        var owner = BookingApiTest.as(c.owner(), "business");
        String id = call(owner, post(PARTNER), "{\"type\":\"LICENSE\"}", 201).at("/request/id").asString();
        String confirmed = upload(owner, PARTNER, id);
        call(owner, post(PARTNER + "/" + id + "/documents/" + confirmed + "/confirm"), null, 200);
        upload(owner, PARTNER, id);
        String original = "verification/" + id + "/" + confirmed;
        STORAGE.objects.put(original, PHOTO);
        call(owner, post(PARTNER + "/" + id + "/submit"), null, 200);
        assertThat(STORAGE.objects.keySet().stream().filter(k -> k.startsWith("verification/" + id + "/")))
                .containsExactly(original + ".clean");
        STORAGE.objects.put(original, PHOTO);
        decide(id, "START", "", 200);
        assertThat(STORAGE.objects).doesNotContainKey(original);
    }

    @Test
    void deletingACreatorKeepsWhatAnotherOwnerUploaded() throws Exception {
        Company c = company();
        String other = "second-" + UUID.randomUUID();
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, CAST(:p AS uuid), 'OWNER')")
                .param("s", other).param("p", c.partner()).update();
        var creator = BookingApiTest.as(c.owner(), "business");
        String id = call(creator, post(PARTNER), "{\"type\":\"LICENSE\"}", 201).at("/request/id").asString();
        String own = upload(creator, PARTNER, id);
        String theirs = upload(BookingApiTest.as(other, "business"), PARTNER, id);
        jdbc.sql("DELETE FROM partner_member WHERE subject = :s").param("s", c.owner()).update();

        deleteAccount(c.owner());

        assertThat(STORAGE.objects).doesNotContainKey("verification/" + id + "/" + own).containsKey("verification/" + id + "/" + theirs);
        assertThat(count("SELECT count(*) FROM verification_request WHERE status = 'DRAFT' AND submitted_by = 'erased' "
                + "AND id = CAST(:v AS uuid)", id)).isOne();
    }

    /** Restriction texts (V121), verification uploads (V122) and privacy records (V123) of one person go together. */
    @Test
    void oneDeletionErasesRestrictionVerificationAndPrivacyData() throws Exception {
        Company c = company();
        String subject = c.owner();
        var owner = BookingApiTest.as(subject, "business");
        String id = call(owner, post(PARTNER), "{\"type\":\"LICENSE\"}", 201).at("/request/id").asString();
        String document = upload(owner, PARTNER, id);
        jdbc.sql("INSERT INTO partner_member(subject, partner_id, role) VALUES (:s, CAST(:p AS uuid), 'OWNER')")
                .param("s", "second-" + UUID.randomUUID()).param("p", c.partner()).update();
        jdbc.sql("DELETE FROM partner_member WHERE subject = :s").param("s", subject).update();
        UUID restriction = UUID.randomUUID();
        jdbc.sql("INSERT INTO account_restriction (id, subject_type, subject_id, reason, party_note, source, created_by) "
                + "VALUES (:id, 'client', :s, 'about them', 'note', 'operator', 'op')").param("id", restriction).param("s", subject).update();
        jdbc.sql("INSERT INTO restriction_appeal (id, restriction_id, message, created_by) VALUES (:id, :r, 'my words', :s)")
                .param("id", UUID.randomUUID()).param("r", restriction).param("s", subject).update();
        jdbc.sql("INSERT INTO legal_acceptance(subject, document, version) VALUES (:s, 'terms', 'draft-1')").param("s", subject).update();
        jdbc.sql("INSERT INTO account_data_export(subject, exported_at) VALUES (:s, current_timestamp)").param("s", subject).update();

        deleteAccount(subject);

        assertThat(STORAGE.objects).doesNotContainKey("verification/" + id + "/" + document);
        assertThat(count("SELECT count(*) FROM verification_document WHERE request_id = CAST(:v AS uuid)", id)).isZero();
        assertThat(count("SELECT count(*) FROM verification_request WHERE submitted_by = :v", subject)).isZero();
        assertThat(count("SELECT count(*) FROM account_restriction r JOIN restriction_appeal a ON a.restriction_id = r.id "
                + "WHERE r.subject_id = :v AND num_nonnulls(r.reason, r.party_note, a.message) = 0", subject)).isOne();
        assertThat(count("SELECT (SELECT count(*) FROM legal_acceptance WHERE subject = :v) "
                + "+ (SELECT count(*) FROM account_data_export WHERE subject = :v)", subject)).isZero();
    }

    private String approved(RequestPostProcessor pro, String extra) throws Exception {
        String id = submitted(pro, PRO, "IDENTITY");
        decide(id, "START", "", 200);
        decide(id, "APPROVE", extra, 200);
        return id;
    }
}
