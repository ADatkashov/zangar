package com.zangar.homeservices;

import com.zangar.homeservices.restrictions.application.RestrictionExpiry;
import java.time.Instant;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.ObjectMapper;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/** Restrictions, their history, expiry and appeals: what is refused, who sees what, and that history is kept. */
@SpringBootTest
@AutoConfigureMockMvc
class RestrictionApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) { props(r); }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired RestrictionExpiry expiry;

    private static final String LIST = "/api/v1/control/restrictions";
    private static final String MINE = "/api/v1/me/restrictions";

    private String operator(String role) {
        String subject = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, invited_by) VALUES (:s, 'Op', :r, 'test')")
                .param("s", subject).param("r", role).update();
        return subject;
    }

    private static RequestPostProcessor as(String operator) { return OperatorRbacTest.operator(operator); }

    private ResultActions send(MockHttpServletRequestBuilder request, RequestPostProcessor who, String body) throws Exception {
        return mvc.perform(request.with(who).contentType(MediaType.APPLICATION_JSON).content(body));
    }

    private String first(String subjectId, String operator) throws Exception {
        String json = mvc.perform(get(LIST).param("subjectId", subjectId).param("state", "all").with(as(operator)))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        return new ObjectMapper().readTree(json).get("items").get(0).get("id").asString();
    }

    private ResultActions order(String client) throws Exception {
        String body = """
                {"serviceId":"%s","slot":"%s","street":"ул. Абая 10","apartment":"25","latitude":43.24,"longitude":76.89}"""
                .formatted(UUID.randomUUID(), BookingApiTest.slot(23, 10));
        return send(post("/api/v1/booking-requests").header("Idempotency-Key", "k-" + BookingApiTest.uid()),
                BookingApiTest.as(client, "consumer"), body);
    }

    private static String later(long seconds) { return Instant.now().plusSeconds(seconds).toString(); }

    @Test void clientRestrictionIsRecordedReadableAppealableAndDecidedOnce() throws Exception {
        String client = new JobFlow(mvc).jobAtArrived(31).client();
        String support = operator("support");
        String base = "/api/v1/control/clients/" + client;
        send(post(base + "/block"), as(support), "{\"reason\":\"fake orders\",\"partyNote\":\"Repeated no-shows\"}").andExpect(status().isOk());
        order(client).andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_blocked"));

        mvc.perform(get(LIST).param("subjectId", client).with(as(support))).andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(1)).andExpect(jsonPath("$.items[0].reason").value("fake orders"))
                .andExpect(jsonPath("$.items[0].createdBy").value(support));
        String id = first(client, support);
        // The person sees the note, never the internal reason or the operator.
        mvc.perform(get(MINE).with(BookingApiTest.as(client, "consumer"))).andExpect(status().isOk())
                .andExpect(jsonPath("$[0].partyNote").value("Repeated no-shows")).andExpect(jsonPath("$[0].refuses").value("new_orders"))
                .andExpect(jsonPath("$[0].canAppeal").value(true)).andExpect(jsonPath("$[0].reason").doesNotExist())
                .andExpect(jsonPath("$[0].createdBy").doesNotExist());
        mvc.perform(get(MINE).with(BookingApiTest.as("someone-else", "consumer"))).andExpect(jsonPath("$.length()").value(0));
        send(post(MINE + "/" + id + "/appeal"), BookingApiTest.as("someone-else", "consumer"), "{\"message\":\"x\"}")
                .andExpect(status().isNotFound());
        send(post(MINE + "/" + id + "/appeal"), BookingApiTest.as(client, "consumer"), "{\"message\":\"  \"}").andExpect(status().isBadRequest());
        send(post(MINE + "/" + id + "/appeal"), BookingApiTest.as(client, "consumer"), "{\"message\":\"I was there\"}")
                .andExpect(status().isCreated()).andExpect(jsonPath("$.appeal.status").value("pending")).andExpect(jsonPath("$.canAppeal").value(false));
        send(post(MINE + "/" + id + "/appeal"), BookingApiTest.as(client, "consumer"), "{\"message\":\"again\"}")
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("appeal_exists"));
        mvc.perform(get(LIST).param("subjectId", client).param("pendingAppeal", "true").with(as(support)))
                .andExpect(jsonPath("$.items[0].appeal.message").value("I was there"));

        String decision = LIST + "/" + id + "/appeal-decision";
        send(post(decision), as(support), "{\"decision\":\"accept\"}").andExpect(status().isBadRequest());
        send(post(decision), as(operator("catalog")), "{\"decision\":\"accept\",\"reason\":\"no\"}").andExpect(status().isNotFound());
        send(post(decision), as(operator("finance")), "{\"decision\":\"accept\",\"reason\":\"no\"}").andExpect(status().isForbidden());
        send(post(decision), as(support), "{\"decision\":\"accept\",\"reason\":\"Confirmed with the company\"}")
                .andExpect(status().isOk()).andExpect(jsonPath("$.liftKind").value("appeal"))
                .andExpect(jsonPath("$.appeal.status").value("accepted"));
        send(post(decision), as(support), "{\"decision\":\"reject\",\"reason\":\"again\"}").andExpect(status().isConflict());
        order(client).andExpect(status().isNotFound());
        mvc.perform(get(MINE).with(BookingApiTest.as(client, "consumer")))
                .andExpect(jsonPath("$[0].appeal.decisionReason").value("Confirmed with the company"));

        assertThat(jdbc.sql("SELECT count(*) FROM control_audit_log WHERE target_id = :s AND action = 'client.appeal_accepted'")
                .param("s", client).query(Long.class).single()).isEqualTo(1);
        assertThat(jdbc.sql("SELECT type FROM security_event WHERE resource_id = :s ORDER BY id").param("s", client)
                .query(String.class).list()).containsExactly("client_blocked", "appeal_filed", "appeal_decided");
        assertThatThrownBy(() -> jdbc.sql("DELETE FROM account_restriction WHERE subject_id = :s").param("s", client).update())
                .hasMessageContaining("never deleted");
        assertThatThrownBy(() -> jdbc.sql("UPDATE account_restriction SET reason = 'rewritten' WHERE subject_id = :s")
                .param("s", client).update()).hasMessageContaining("only be ended once");
    }

    @Test void expiryEndsTheRestrictionAndIsKeptInHistory() throws Exception {
        String client = new JobFlow(mvc).jobAtArrived(32).client();
        String support = operator("support");
        String base = "/api/v1/control/clients/" + client;
        send(post(base + "/block"), as(support), "{\"reason\":\"x\",\"expiresAt\":\"" + later(-60) + "\"}")
                .andExpect(status().isUnprocessableEntity()).andExpect(jsonPath("$.code").value("invalid_expiry"));
        send(post(base + "/block"), as(support), "{\"reason\":\"cool down\",\"expiresAt\":\"" + later(2) + "\"}").andExpect(status().isOk());
        order(client).andExpect(status().isForbidden());
        Thread.sleep(2500);
        // Not refused after the expiry, even before the job has run.
        order(client).andExpect(status().isNotFound());
        expiry.sweep();
        mvc.perform(get(LIST).param("subjectId", client).param("state", "all").with(as(support)))
                .andExpect(jsonPath("$.items[0].liftKind").value("expired")).andExpect(jsonPath("$.items[0].liftedBy").value("system"));
        mvc.perform(get(base).with(as(support))).andExpect(jsonPath("$.block").doesNotExist());
        // A new restriction is a new record; the old one stays.
        send(post(base + "/block"), as(support), "{\"reason\":\"again\"}").andExpect(status().isOk());
        mvc.perform(get(LIST).param("subjectId", client).param("state", "all").with(as(support))).andExpect(jsonPath("$.total").value(2));
        mvc.perform(get(LIST).param("subjectId", client).with(as(support))).andExpect(jsonPath("$.total").value(1));
        mvc.perform(get(LIST).param("subjectId", client).param("state", "ended").param("limit", "1").with(as(support)))
                .andExpect(jsonPath("$.total").value(1));
    }

    @Test void specialistRestrictionRecordsItsReasonAndAnExpiryLiftsTheFlag() throws Exception {
        var job = new JobFlow(mvc).jobAtArrived(33);
        UUID specialist = jdbc.sql("SELECT specialist_id FROM booking_request WHERE consumer_subject = :s")
                .param("s", job.client()).query(UUID.class).single();
        String pro = jdbc.sql("SELECT subject FROM specialist WHERE id = :i").param("i", specialist).query(String.class).single();
        String catalog = operator("catalog");
        String flag = "/api/v1/control/specialists/" + specialist + "/restriction";
        // Installed Control builds send no reason: accepted and recorded as not given.
        send(put(flag), as(catalog), "{\"restricted\":true}").andExpect(status().isNoContent());
        mvc.perform(get(LIST).param("subjectId", specialist.toString()).param("state", "active").with(as(catalog)))
                .andExpect(jsonPath("$.items[0].reason").value("not_given"));
        send(put(flag), as(catalog), "{\"restricted\":false}").andExpect(status().isNoContent());
        send(put(flag), as(catalog), "{\"restricted\":true,\"reason\":\"check documents\",\"expiresAt\":\"" + later(2) + "\"}")
                .andExpect(status().isNoContent());
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(pro, "pro")))
                .andExpect(status().isForbidden()).andExpect(jsonPath("$.code").value("account_restricted"));
        mvc.perform(get(MINE).with(BookingApiTest.as(pro, "pro"))).andExpect(jsonPath("$[0].refuses").value("pro_workspace"));
        // Support sees client restrictions only.
        mvc.perform(get(LIST).param("subjectId", specialist.toString()).with(as(operator("support")))).andExpect(jsonPath("$.total").value(0));
        mvc.perform(get(LIST).param("subjectId", specialist.toString()).with(as(catalog))).andExpect(jsonPath("$.total").value(1));
        Thread.sleep(2500);
        expiry.sweep();
        mvc.perform(get("/api/v1/pro/jobs").with(BookingApiTest.as(pro, "pro"))).andExpect(status().isOk());

        send(put(flag), as(catalog), "{\"restricted\":true,\"reason\":\"second\"}").andExpect(status().isNoContent());
        send(put(flag), as(catalog), "{\"restricted\":false,\"reason\":\"resolved\"}").andExpect(status().isNoContent());
        mvc.perform(get(LIST).param("subjectId", specialist.toString()).param("state", "ended").with(as(catalog)))
                .andExpect(jsonPath("$.total").value(3)).andExpect(jsonPath("$.items[0].liftReason").value("resolved"));
    }

    private long active(String subjectId) {
        return jdbc.sql("SELECT count(*) FROM account_restriction WHERE subject_id = :s AND lifted_at IS NULL")
                .param("s", subjectId).query(Long.class).single();
    }

    @Test void staleRecordsFromAnInstanceWithoutTheLedgerAreClosed() throws Exception {
        String client = new JobFlow(mvc).jobAtArrived(34).client();
        String support = operator("support");
        String base = "/api/v1/control/clients/" + client;
        send(post(base + "/block"), as(support), "{\"reason\":\"first\"}").andExpect(status().isOk());
        // An old instance removes the block only.
        jdbc.sql("DELETE FROM control_client_block WHERE subject = :s").param("s", client).update();
        send(post(base + "/block"), as(support), "{\"reason\":\"second\"}").andExpect(status().isOk());
        assertThat(active(client)).isEqualTo(1);
        jdbc.sql("DELETE FROM control_client_block WHERE subject = :s").param("s", client).update();
        mvc.perform(post(base + "/unblock").with(as(support))).andExpect(status().isNoContent());
        assertThat(active(client)).isZero();
        assertThat(jdbc.sql("SELECT lift_kind || ':' || lift_reason FROM account_restriction WHERE subject_id = :s "
                + "AND lift_kind = 'operator'").param("s", client).query(String.class).single()).isEqualTo("operator:not_given");
        assertThat(jdbc.sql("SELECT count(*) FROM control_audit_log WHERE target_id = :s AND reason IS NOT NULL")
                .param("s", client).query(Long.class).single()).isZero();
    }

    @Test void repeatingWithOtherTermsIsRefusedAndTheSameTermsAreNot() throws Exception {
        String client = new JobFlow(mvc).jobAtArrived(35).client();
        String support = operator("support");
        String base = "/api/v1/control/clients/" + client;
        String body = "{\"reason\":\"x\",\"partyNote\":\"note\",\"expiresAt\":\"" + later(3600) + "\"}";
        send(post(base + "/block"), as(support), body).andExpect(status().isOk());
        send(post(base + "/block"), as(support), body).andExpect(status().isOk());
        send(post(base + "/block"), as(support), "{\"reason\":\"x\"}").andExpect(status().isOk());
        send(post(base + "/block"), as(support), "{\"reason\":\"x\",\"expiresAt\":\"" + later(7200) + "\"}")
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("already_restricted"));
        send(post(base + "/block"), as(support), "{\"reason\":\"x\",\"partyNote\":\"other\"}").andExpect(status().isConflict());
    }

    @Test void approvalKeepsAnOperatorRestrictionAndAMovedSpecialistIsNeverRecordedAsLifted() throws Exception {
        var job = new JobFlow(mvc).jobAtArrived(36);
        UUID specialist = jdbc.sql("SELECT specialist_id FROM booking_request WHERE consumer_subject = :s")
                .param("s", job.client()).query(UUID.class).single();
        String pro = jdbc.sql("SELECT subject FROM specialist WHERE id = :i").param("i", specialist).query(String.class).single();
        String catalog = operator("catalog");
        String flag = "/api/v1/control/specialists/" + specialist + "/restriction";
        send(put(flag), as(catalog), "{\"restricted\":true,\"reason\":\"operator\"}").andExpect(status().isNoContent());
        UUID request = UUID.randomUUID();
        jdbc.sql("DELETE FROM specialist_connection_request WHERE specialist_id = :s").param("s", specialist).update();
        jdbc.sql("INSERT INTO specialist_connection_request (id, specialist_id) VALUES (:id, :s)")
                .param("id", request).param("s", specialist).update();
        send(post("/api/v1/control/specialist-requests/" + request + "/decision"), BookingApiTest.control(), "{\"decision\":\"approved\"}")
                .andExpect(status().isOk());
        assertThat(jdbc.sql("SELECT restricted FROM specialist WHERE id = :i").param("i", specialist).query(Boolean.class).single()).isTrue();
        assertThat(active(specialist.toString())).isEqualTo(1);

        String id = first(specialist.toString(), catalog);
        send(post(MINE + "/" + id + "/appeal"), BookingApiTest.as(pro, "pro"), "{\"message\":\"please\"}").andExpect(status().isCreated());
        // The ledger row of a specialist this database no longer holds: nothing may claim it was lifted.
        String elsewhere = UUID.randomUUID().toString();
        UUID moved = UUID.randomUUID();
        jdbc.sql("INSERT INTO account_restriction (id, subject_type, subject_id, reason, source, created_by, expires_at) "
                + "VALUES (:id, 'specialist', :s, 'r', 'operator', 'op', clock_timestamp() - interval '1 minute')")
                .param("id", moved).param("s", elsewhere).update();
        expiry.sweep();
        assertThat(active(elsewhere)).isEqualTo(1);
        jdbc.sql("UPDATE account_restriction SET lifted_at = clock_timestamp(), lifted_by = 'test', lift_kind = 'superseded' WHERE id = :id")
                .param("id", moved).update();
        UUID appealed = UUID.randomUUID();
        jdbc.sql("INSERT INTO account_restriction (id, subject_type, subject_id, reason, source, created_by) "
                + "VALUES (:id, 'specialist', :s, 'r', 'operator', 'op')").param("id", appealed).param("s", elsewhere).update();
        jdbc.sql("INSERT INTO restriction_appeal (id, restriction_id, message, created_by) VALUES (:id, :r, 'm', 'x')")
                .param("id", UUID.randomUUID()).param("r", appealed).update();
        send(post(LIST + "/" + appealed + "/appeal-decision"), as(catalog), "{\"decision\":\"accept\",\"reason\":\"ok\"}")
                .andExpect(status().isConflict()).andExpect(jsonPath("$.code").value("restriction_elsewhere"));
        assertThat(active(elsewhere)).isEqualTo(1);
        // Old Control builds lift without a reason.
        send(put(flag), as(catalog), "{\"restricted\":false}").andExpect(status().isNoContent());
        assertThat(active(specialist.toString())).isZero();
    }

    @Test void deniedWithoutAPermissionOrARole() throws Exception {
        mvc.perform(get(LIST)).andExpect(status().isUnauthorized());
        mvc.perform(get(LIST).with(as(operator("finance")))).andExpect(status().isForbidden());
        mvc.perform(get(LIST).with(BookingApiTest.as("c", "consumer"))).andExpect(status().isForbidden());
        mvc.perform(get(MINE)).andExpect(status().isUnauthorized());
        mvc.perform(get(MINE).with(BookingApiTest.as("b", "business"))).andExpect(status().isForbidden());
    }
}
