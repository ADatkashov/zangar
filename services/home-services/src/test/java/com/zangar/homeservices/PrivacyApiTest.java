package com.zangar.homeservices;

import com.zangar.homeservices.account.infrastructure.DataExportRepository;
import java.util.UUID;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.atomic.AtomicInteger;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoSpyBean;
import org.springframework.test.web.servlet.MockMvc;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.hasItem;
import static org.hamcrest.Matchers.nullValue;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.doThrow;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
class PrivacyApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        r.add("zangar.data-export.max-rows", () -> "3");
        r.add("zangar.data-export.concurrent", () -> "1");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @MockitoSpyBean DataExportRepository repository;

    private String export(String subject) throws Exception {
        return mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(subject, "consumer")))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
    }

    private int attempts(String subject) {
        return jdbc.sql("SELECT count(*) FROM account_data_export WHERE subject = :s").param("s", subject)
                .query(Integer.class).single();
    }

    private static String person() {
        return "privacy-" + BookingApiTest.uid();
    }

    private void support(String owner, String text) {
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO support_request(id, owner_subject, category, message) VALUES (:id, :s, 'app', :m)")
                .param("id", id).param("s", owner).param("m", text).update();
        jdbc.sql("INSERT INTO support_message(id, support_id, author_role, author_subject, body) VALUES (:id, :r, 'control', 'operator-x', 'operator words')")
                .param("id", UUID.randomUUID()).param("r", id).update();
    }

    @Test
    void exportHoldsOnlyTheCallersOwnData() throws Exception {
        String me = person(), other = person();
        for (String[] p : new String[][] {{me, "Mine"}, {other, "Theirs"}}) {
            mvc.perform(put("/api/v1/me/profile").with(BookingApiTest.as(p[0], "consumer")).contentType("application/json")
                    .content("{\"displayName\":\"" + p[1] + "\"}")).andExpect(status().isOk());
            support(p[0], p[1] + " question");
        }
        String body = mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data.profile[0].display_name").value("Mine"))
                .andExpect(jsonPath("$.data.supportRequests.length()").value(1))
                .andExpect(jsonPath("$.data.orders").isArray())
                .andReturn().getResponse().getContentAsString();
        assertThat(body).contains("Mine question").doesNotContain("Theirs", "operator words", "operator-x", other);
        assertThat(jdbc.sql("SELECT count(*) FROM security_event WHERE action = 'account.data_export' AND actor_subject = :s")
                .param("s", me).query(Integer.class).single()).isEqualTo(1);
    }

    @Test
    void exportIsLimitedPerPersonAndNeedsASignIn() throws Exception {
        String me = person();
        for (int i = 0; i < 3; i++) {
            mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk());
        }
        mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer")))
                .andExpect(status().isTooManyRequests()).andExpect(jsonPath("$.code").value("export_rate_limited"));
        mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(person(), "consumer"))).andExpect(status().isOk());
        mvc.perform(post("/api/v1/me/data-export")).andExpect(status().isUnauthorized());
    }

    @Test
    void acceptanceRecordsTheCurrentVersionOnceAndCannotBeChanged() throws Exception {
        String me = person();
        mvc.perform(get("/api/v1/me/legal").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.documents[0].accepted").value(false))
                .andExpect(jsonPath("$.documents[0].draft").value(true));
        for (int i = 0; i < 2; i++) {
            accept(me, "terms", "draft-2026-12-23").andExpect(status().isOk())
                    .andExpect(jsonPath("$.documents[0].accepted").value(true))
                    .andExpect(jsonPath("$.documents[1].accepted").value(false));
        }
        accept(me, "privacy", "1.0").andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("legal_version_outdated"));
        accept(me, "cookies", "draft-2026-12-23").andExpect(status().isBadRequest());
        assertThat(jdbc.sql("SELECT count(*) FROM legal_acceptance WHERE subject = :s").param("s", me).query(Integer.class).single())
                .isEqualTo(1);
        for (String change : new String[] {"UPDATE legal_acceptance SET version = 'x'", "DELETE FROM legal_acceptance"}) {
            assertThatThrownBy(() -> jdbc.sql(change + " WHERE subject = :s").param("s", me).update())
                    .hasMessageContaining("append-only");
        }
    }

    @Test
    void exportNamesWhatWasOrderedAndHoldsTheOtherOwnRecords() throws Exception {
        var booking = new BookingApiTest();
        booking.mvc = mvc;
        String me = person(), friend = person();
        var offer = booking.offer(booking.partner(), "almaty", "Socket repair");
        String order = booking.body(booking.book(me, "key-" + BookingApiTest.uid(), offer, BookingApiTest.slot(8, 10), 201))
                .get("id").asString();
        jdbc.sql("""
                INSERT INTO estimate(id, booking_id, kind, title, amount_tenge, note, proposed_by)
                SELECT gen_random_uuid(), CAST(:b AS uuid), 'estimate', 'New socket', 4000, 'master words', id FROM specialist LIMIT 1""")
                .param("b", order).update();
        jdbc.sql("""
                UPDATE estimate SET previous_revisions = '[{"revision":1,"title":"Old socket","note":"earlier master words"}]'
                WHERE booking_id = CAST(:b AS uuid)""").param("b", order).update();
        jdbc.sql("INSERT INTO mkt_referral(id, referrer_subject, referee_subject) VALUES (gen_random_uuid(), :a, :b)")
                .param("a", me).param("b", friend).update();
        jdbc.sql("INSERT INTO mkt_attribution_touch(subject, source) VALUES (:s, 'partner-site')").param("s", me).update();
        String body = export(me);
        assertThat(body).contains("\"service_title\":\"Socket repair\"", "New socket", "Old socket", "\"role\":\"referrer\"", "partner-site")
                .doesNotContain(friend, "master words");
    }

    @Test
    void exportHoldsOwnRestrictionsAppealsAndVerificationWithoutStaffData() throws Exception {
        var booking = new BookingApiTest();
        booking.mvc = mvc;
        booking.partner();
        String me = person(), other = person();
        for (String who : new String[] {me, other}) {
            String mark = who.equals(me) ? "mine" : "theirs";
            UUID specialist = UUID.randomUUID(), restriction = UUID.randomUUID(), request = UUID.randomUUID();
            jdbc.sql("INSERT INTO specialist(id, partner_id, name, subject) SELECT :id, id, 'A', :s FROM partner LIMIT 1")
                    .param("id", specialist).param("s", who).update();
            jdbc.sql("""
                    INSERT INTO account_restriction (id, subject_type, subject_id, reason, party_note, source, created_by)
                    VALUES (:id, 'specialist', :sp, 'internal words', :note, 'operator', 'operator-x')""")
                    .param("id", restriction).param("sp", specialist.toString()).param("note", mark + " note").update();
            jdbc.sql("INSERT INTO restriction_appeal (id, restriction_id, message, created_by) VALUES (gen_random_uuid(), :r, :m, :s)")
                    .param("r", restriction).param("m", mark + " appeal").param("s", who).update();
            jdbc.sql("""
                    UPDATE restriction_appeal SET status = 'rejected', decided_by = 'operator-x', decided_at = clock_timestamp(),
                        decision_reason = :d WHERE restriction_id = :r""")
                    .param("d", mark + " answer").param("r", restriction).update();
            jdbc.sql("""
                    INSERT INTO verification_request (id, subject_type, subject_id, subject_name, partner_id, type, status,
                        submitted_by, provider, decision_reason)
                    SELECT :id, 'specialist', :sp, 'A', partner_id, 'IDENTITY', 'REJECTED', :s, 'manual', :reason
                    FROM specialist WHERE id = :sp""")
                    .param("id", request).param("sp", specialist).param("s", who).param("reason", mark + " rejection").update();
            jdbc.sql("""
                    INSERT INTO verification_document (id, request_id, storage_key, uploaded_by, content_type, size_bytes)
                    VALUES (gen_random_uuid(), :r, :k, :s, 'image/png', 10)""")
                    .param("r", request).param("k", "secret-key-" + UUID.randomUUID()).param("s", who).update();
        }
        assertThat(export(me))
                .contains("mine note", "mine appeal", "mine answer", "mine rejection", "\"status\":\"active\"", "REJECTED")
                .doesNotContain("theirs", "internal words", "operator-x", "secret-key");
    }

    @Test
    void photosUploadedForSomeoneElsesThreadAreLeftOut() throws Exception {
        String me = person(), other = person();
        support(me, "Mine question");
        support(other, "Theirs question");
        for (String[] photo : new String[][] {{me, "image/png"}, {other, "image/webp"}}) {
            jdbc.sql("""
                    INSERT INTO thread_photo(id, owner_subject, support_request_id, content_type, size_bytes, storage_key)
                    SELECT gen_random_uuid(), :me, id, :type, 10, :key FROM support_request WHERE owner_subject = :owner""")
                    .param("me", me).param("owner", photo[0]).param("type", photo[1]).param("key", "k-" + UUID.randomUUID()).update();
        }
        assertThat(export(me)).contains("image/png").doesNotContain("image/webp");
    }

    @Test
    void longListsAreCutAndSaidSoAndMissingSessionsAreSaidSo() throws Exception {
        String me = person();
        for (int i = 0; i < 4; i++) {
            jdbc.sql("INSERT INTO user_address(id, owner_subject, street) VALUES (gen_random_uuid(), :s, 'x')").param("s", me).update();
        }
        mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$.data.addresses.length()").value(3))
                .andExpect(jsonPath("$.truncated[0]").value("addresses"))
                .andExpect(jsonPath("$.sessions").value(nullValue()))
                .andExpect(jsonPath("$.notIncluded", hasItem(containsString("Current sessions"))));
    }

    @Test
    void aFailedExportDoesNotCountAndOnlyOneIsAssembledAtATime() throws Exception {
        String me = person(), other = person();
        doThrow(new IllegalStateException("broken")).when(repository).personData(eq(me), anyInt());
        mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer"))).andExpect(status().is5xxServerError());
        assertThat(attempts(me)).isZero();
        var during = new AtomicInteger();
        doAnswer(call -> {
            // Another person asks while this export is being assembled.
            during.set(CompletableFuture.supplyAsync(() -> statusOfExport(other)).get());
            return call.callRealMethod();
        }).when(repository).personData(eq(me), anyInt());
        export(me);
        assertThat(during.get()).isEqualTo(503);
        assertThat(attempts(other)).isZero();
        export(other);
    }

    private int statusOfExport(String subject) {
        try {
            return mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(subject, "consumer")))
                    .andReturn().getResponse().getStatus();
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }

    @Test
    void anErasedAccountCanWriteNothingNew() throws Exception {
        String me = person();
        jdbc.sql("""
                INSERT INTO account_deletion_request(subject, status, requested_at, scheduled_for, completed_at)
                VALUES (:s, 'completed', current_timestamp, current_timestamp, current_timestamp)""").param("s", me).update();
        accept(me, "terms", "draft-2026-12-23").andExpect(status().isGone()).andExpect(jsonPath("$.code").value("account_deleted"));
        mvc.perform(post("/api/v1/me/data-export").with(BookingApiTest.as(me, "consumer"))).andExpect(status().isGone());
        assertThat(attempts(me)).isZero();
    }

    private org.springframework.test.web.servlet.ResultActions accept(String sub, String document, String version) throws Exception {
        return mvc.perform(post("/api/v1/me/legal/acceptances").with(BookingApiTest.as(sub, "consumer"))
                .contentType("application/json")
                .content("{\"document\":\"" + document + "\",\"version\":\"" + version + "\"}"));
    }
}
