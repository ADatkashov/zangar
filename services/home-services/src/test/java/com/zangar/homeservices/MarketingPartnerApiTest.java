package com.zangar.homeservices;

import com.zangar.homeservices.marketing.application.PartnerRetentionSweeper;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.dao.DataAccessException;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;
import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

/** Partner CRM (contacts only for PARTNER_LEADS, erasure, immutable history) and sourced market intelligence. */
@SpringBootTest(properties = "zangar.marketing.partner-retention-enabled=true")
@AutoConfigureMockMvc
@ExtendWith(OutputCaptureExtension.class)
class MarketingPartnerApiTest extends IntegrationBase {
    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("partner_crm");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired PartnerRetentionSweeper sweeper;

    private static final String CTL = "/api/v1/control/marketing";
    private static final String LEADS = CTL + "/partner-leads";
    private static final String PHONE = "+77015550199";
    private static final String EMAIL = "contact.person@example.kz";

    private JsonNode call(org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder request, String body, int expected)
            throws Exception {
        request.with(BookingApiTest.control());
        if (body != null) request.contentType("application/json").content(body);
        var result = mvc.perform(request).andReturn();
        assertThat(result.getResponse().getStatus()).as(result.getResponse().getContentAsString()).isEqualTo(expected);
        return BookingApiTest.JSON.readTree(result.getResponse().getContentAsString());
    }

    private static String lead(String extra) {
        return "{\"type\":\"company\",\"direction\":\"home-services\",\"city\":\"almaty\",\"source\":\"inbound_request\","
                + "\"organisationName\":\"Org Secretname\",\"contactName\":\"Person Secretname\",\"contactPhone\":\"" + PHONE
                + "\",\"contactEmail\":\"" + EMAIL + "\",\"consentNote\":\"Secretname wrote to us first\"" + extra + "}";
    }

    private String create() throws Exception {
        return call(post(LEADS), lead(""), 201).get("lead").get("id").asString();
    }

    private void stage(String id, String stage, int expected) throws Exception {
        String reason = "LOST".equals(stage) ? ",\"lostReason\":\"terms\"" : "";
        call(post(LEADS + "/" + id + "/stage"), "{\"stage\":\"" + stage + "\"" + reason + "}", expected);
    }

    @Test void onlyPartnerLeadHoldersSeeContacts() throws Exception {
        String id = create();
        for (String role : List.of("marketing_analyst", "support", "finance", "catalog", "analyst")) {
            var who = operator(role);
            for (String path : List.of(LEADS, LEADS + "/" + id, LEADS + "/funnel")) {
                assertThat(mvc.perform(get(path).with(who)).andReturn().getResponse().getStatus()).as(role + " " + path).isEqualTo(403);
            }
        }
        assertThat(mvc.perform(get(LEADS + "/" + id).with(operator("marketing_manager"))).andReturn().getResponse().getStatus())
                .isEqualTo(200);
        // Reading market intelligence does not need PARTNER_LEADS; editing it needs MARKETING_WRITE.
        var analyst = operator("marketing_analyst");
        assertThat(mvc.perform(get(CTL + "/market/competitors").with(analyst)).andReturn().getResponse().getStatus()).isEqualTo(200);
        assertThat(mvc.perform(post(CTL + "/market/competitors").with(analyst).contentType("application/json")
                .content("{\"name\":\"n\"}")).andReturn().getResponse().getStatus()).isEqualTo(403);
    }

    @Test void consentNoteAndAContactAreRequired() throws Exception {
        call(post(LEADS), lead("").replace("\"consentNote\":\"Secretname wrote to us first\"", "\"consentNote\":\" \""), 400);
        String none = lead("").replace("\"contactPhone\":\"" + PHONE + "\",", "").replace("\"contactEmail\":\"" + EMAIL + "\",", "");
        assertThat(call(post(LEADS), none, 422).get("code").asString()).isEqualTo("contact_required");
        assertThat(call(post(LEADS), lead(",\"retentionUntil\":\"2000-01-01\""), 422).get("code").asString()).isEqualTo("invalid_retention");
    }

    @Test void erasureRemovesEveryPersonalValueAndNothingLeaksElsewhere(CapturedOutput output) throws Exception {
        String id = create();
        JsonNode listed = call(get(LEADS + "?limit=100"), null, 200);
        assertThat(listed.toString()).doesNotContain(PHONE, EMAIL);
        call(post(LEADS + "/" + id + "/contacts"), "{\"channel\":\"phone\",\"outcome\":\"reached\"}", 200);
        stage(id, "CONTACTED", 200);
        JsonNode erased = call(post(LEADS + "/" + id + "/erase"), null, 200);
        call(post(LEADS + "/" + id + "/erase"), null, 200);
        assertThat(erased.toString()).doesNotContain("Secretname", PHONE, EMAIL);
        assertThat(erased.get("lead").get("erasedAt").isNull()).isFalse();
        assertThat(erased.get("stageHistory").size()).isEqualTo(2);
        assertThat(jdbc.sql("SELECT row_to_json(l)::text FROM mkt_partner_lead l WHERE id = :id::uuid").param("id", id)
                .query(String.class).single()).doesNotContain("Secretname", PHONE, EMAIL);
        for (String table : List.of("control_configuration_event", "mkt_partner_stage_event", "mkt_partner_contact_event")) {
            assertThat(jdbc.sql("SELECT coalesce(string_agg(row_to_json(t)::text, ''), '') FROM " + table + " t")
                    .query(String.class).single()).as(table).doesNotContain("Secretname", PHONE, EMAIL);
        }
        assertThat(output.getAll()).doesNotContain(PHONE, EMAIL, "Secretname");
        assertThat(call(put(LEADS + "/" + id), lead(""), 409).get("code").asString()).isEqualTo("lead_erased");
    }

    @Test void retentionSweepAnonymisesOnlyExpiredLeads() throws Exception {
        String expired = create();
        String current = create();
        jdbc.sql("UPDATE mkt_partner_lead SET retention_until = current_date - 2 WHERE id = :id::uuid").param("id", expired).update();
        assertThat(call(get(LEADS + "?retentionDue=true"), null, 200).toString()).contains(expired).doesNotContain(current);
        sweeper.sweep();
        assertThat(call(get(LEADS + "/" + expired), null, 200).get("lead").get("contactName").isNull()).isTrue();
        assertThat(call(get(LEADS + "/" + current), null, 200).get("lead").get("contactPhone").asString()).isEqualTo(PHONE);
    }

    @Test void unprocessedLeadsAreAnonymisedAfterNinetyDaysOnceAndAudited() throws Exception {
        String stale = create();
        String contacted = create();
        String moved = create();
        String recent = create();
        call(post(LEADS + "/" + contacted + "/contacts"), "{\"channel\":\"phone\",\"outcome\":\"reached\"}", 200);
        stage(moved, "CONTACTED", 200);
        stage(moved, "LOST", 200);
        stage(moved, "NEW_LEAD", 200);
        jdbc.sql("UPDATE mkt_partner_lead SET created_at = now() - interval '91 days' WHERE id IN (:a::uuid, :b::uuid, :c::uuid)")
                .param("a", stale).param("b", contacted).param("c", moved).update();
        jdbc.sql("UPDATE mkt_partner_lead SET created_at = now() - interval '89 days' WHERE id = :id::uuid").param("id", recent).update();
        JsonNode before = call(get(LEADS + "/retention"), null, 200);
        assertThat(before.get("preliminary").asBoolean()).isTrue();
        assertThat(before.get("unprocessedDays").asInt()).isEqualTo(90);
        assertThat(before.get("unprocessedAction").asString()).isEqualTo("anonymise");
        assertThat(before.get("dueNow").asInt()).isEqualTo(1);
        sweeper.sweep();
        sweeper.sweep();
        assertThat(call(get(LEADS + "/" + stale), null, 200).get("lead").get("contactPhone").isNull()).isTrue();
        for (String kept : List.of(contacted, moved, recent)) {
            assertThat(call(get(LEADS + "/" + kept), null, 200).get("lead").get("contactPhone").asString()).isEqualTo(PHONE);
        }
        assertThat(jdbc.sql("SELECT count(*) FROM control_configuration_event WHERE resource_id = :id "
                + "AND actor_subject = 'system:retention'").param("id", stale).query(Long.class).single()).isEqualTo(1);
        JsonNode after = call(get(LEADS + "/retention"), null, 200);
        assertThat(after.get("dueNow").asInt()).isZero();
        assertThat(after.get("anonymisedTotal").asInt()).isGreaterThanOrEqualTo(1);
    }

    @Test void stageHistoryIsAppendOnlyAndTransitionsAreGuarded() throws Exception {
        String id = create();
        stage(id, "INTERESTED", 200);
        stage(id, "NEW_LEAD", 409);
        stage(id, "LOST", 200);
        stage(id, "ACTIVE", 409);
        call(post(LEADS + "/" + id + "/stage"), "{\"stage\":\"CONTACTED\",\"lostReason\":\"terms\"}", 422);
        stage(id, "CONTACTED", 200);
        assertThat(call(get(LEADS + "/" + id), null, 200).get("stageHistory").size()).isEqualTo(4);
        for (String sql : List.of("UPDATE mkt_partner_stage_event SET to_stage = 'ACTIVE'", "DELETE FROM mkt_partner_stage_event")) {
            assertThatThrownBy(() -> jdbc.sql(sql).update()).isInstanceOf(DataAccessException.class);
        }
    }

    @Test void linkedRecordsOnlySuggestAStage() throws Exception {
        String id = create();
        assertThat(call(get(LEADS + "/" + id), null, 200).get("suggestion").get("unavailableReason").asString()).isEqualTo("not_linked");
        UUID partner = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner (id, name) VALUES (:p, 'Linked')").param("p", partner).update();
        JsonNode linked = call(put(LEADS + "/" + id + "/links"), "{\"partnerId\":\"" + partner + "\"}", 200);
        assertThat(linked.get("suggestion").get("stage").asString()).isEqualTo("ONBOARDING");
        assertThat(linked.get("suggestion").get("differsFromManual").asBoolean()).isTrue();
        assertThat(linked.get("lead").get("stage").asString()).isEqualTo("NEW_LEAD");
        UUID offer = UUID.randomUUID();
        jdbc.sql("INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, master_name) "
                + "VALUES (:o, :p, 'almaty', 't', 's', 1, 'm')").param("o", offer).param("p", partner).update();
        jdbc.sql("""
                INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status,
                    idempotency_key, completed_at, slot_minutes)
                VALUES (gen_random_uuid(), :o, :p, 'c', current_timestamp, 's', '1', 'completed', 'partner-crm', current_timestamp, 60)""")
                .param("o", offer).param("p", partner).update();
        JsonNode active = call(get(LEADS + "/" + id), null, 200);
        assertThat(active.get("suggestion").get("stage").asString()).isEqualTo("ACTIVE");
        assertThat(active.get("lead").get("stage").asString()).isEqualTo("NEW_LEAD");
        String other = create();
        assertThat(call(put(LEADS + "/" + other + "/links"), "{\"partnerId\":\"" + partner + "\"}", 409).get("code").asString())
                .isEqualTo("lead_link_taken");
        call(put(LEADS + "/" + other + "/links"), "{\"applicationId\":\"" + UUID.randomUUID() + "\"}", 422);
    }

    @Test void funnelCountsReachedStagesBySourceAndCity() throws Exception {
        String filter = "?source=field_visit";
        String body = lead("").replace("inbound_request", "field_visit");
        String a = call(post(LEADS), body, 201).get("lead").get("id").asString();
        String b = call(post(LEADS), body, 201).get("lead").get("id").asString();
        call(post(LEADS), body, 201);
        stage(a, "REGISTERED", 200);
        stage(b, "CONTACTED", 200);
        stage(b, "LOST", 200);
        JsonNode report = call(get(LEADS + "/funnel" + filter), null, 200);
        assertThat(report.get("total").asInt()).isEqualTo(3);
        assertThat(report.get("lost").asInt()).isEqualTo(1);
        assertThat(report.get("lostByReason").get("terms").asInt()).isEqualTo(1);
        JsonNode contacted = report.get("stages").get(1);
        assertThat(contacted.get("reached").asInt()).isEqualTo(2);
        assertThat(contacted.get("current").asInt()).isZero();
        assertThat(report.get("stages").get(2).get("conversionFromPrevious").asDouble()).isEqualTo(0.5);
        assertThat(report.get("stages").get(6).get("conversionFromPrevious").isNull()).isTrue();
        assertThat(report.get("bySource").get(0).get("key").asString()).isEqualTo("field_visit");
        assertThat(report.get("byCity").get(0).get("key").asString()).isEqualTo("almaty");
    }

    @Test void factsNeedASourceAndTheReportKeepsThemApart() throws Exception {
        assertThat(call(get(CTL + "/market/observations"), null, 200).get("total").asInt()).as("nothing is seeded").isZero();
        String competitor = call(post(CTL + "/market/competitors"), "{\"name\":\"Test rival\"}", 201).get("id").asString();
        call(post(CTL + "/market/competitors"), "{\"name\":\"test RIVAL\"}", 409);
        String base = "{\"competitorId\":\"" + competitor + "\",\"category\":\"tariff\",\"title\":\"t\",\"body\":\"b\",\"kind\":";
        assertThat(call(post(CTL + "/market/observations"), base + "\"confirmed_fact\"}", 422).get("code").asString())
                .isEqualTo("fact_requires_source");
        String source = ",\"sourceUrl\":\"https://example.com/tariffs\",\"retrievedOn\":\"2026-03-02\"";
        assertThat(call(post(CTL + "/market/observations"), base + "\"confirmed_fact\",\"origin\":\"ai\"" + source + "}", 422)
                .get("code").asString()).isEqualTo("not_a_fact");
        String fact = call(post(CTL + "/market/observations"), base + "\"confirmed_fact\"" + source + "}", 201).get("id").asString();
        call(post(CTL + "/market/observations"), base + "\"assumption\",\"retrievedOn\":\"2026-03-03\"}", 201);
        assertThatThrownBy(() -> jdbc.sql("UPDATE mkt_market_observation SET source_url = NULL WHERE kind = 'confirmed_fact'")
                .update()).isInstanceOf(DataAccessException.class);
        String period = CTL + "/market/report?from=2026-03-01&to=2026-03-31";
        JsonNode report = call(get(period), null, 200);
        assertThat(report.get("total").asInt()).isEqualTo(2);
        assertThat(report.get("confirmedFacts").size()).isEqualTo(1);
        assertThat(report.get("assumptions").size()).isEqualTo(1);
        assertThat(report.get("recommendations").size()).isZero();
        call(post(CTL + "/market/observations/" + fact + "/archive"), null, 200);
        assertThat(call(get(period), null, 200).get("total").asInt()).isEqualTo(1);
        call(put(CTL + "/market/observations/" + fact), base + "\"assumption\"}", 409);
    }

    private RequestPostProcessor operator(String role) {
        String subject = role + "-" + BookingApiTest.uid();
        jdbc.sql("INSERT INTO control_operator (subject, display_name, role, active, invited_by) VALUES (:s, 'T', :r, true, 'seed')")
                .param("s", subject).param("r", role).update();
        return jwt().jwt(j -> j.subject(subject).audience(List.of("zangar-api", "zangar-control-api"))
                        .claim("azp", "zangar-control").claim("roles", List.of("control")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }
}
