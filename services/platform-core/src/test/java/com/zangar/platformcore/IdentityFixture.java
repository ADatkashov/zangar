package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;

import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.hub.Inbox;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Timeout;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.ObjectNode;

/** The identity module on a disposable platform_db, with synthetic people only. */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@Timeout(180)
abstract class IdentityFixture {
    static final String ALICE = "subject-alice";
    static final String BORIS = "subject-boris";
    static final Instant T1 = Instant.parse("2026-01-01T10:00:00Z");
    static final Instant T2 = T1.plusSeconds(60);
    static final Instant T3 = T2.plusSeconds(60);
    static final String PHONE_1 = "00000000-0000-0000-0000-000000000001";
    static final String PHONE_2 = "00000000-0000-0000-0000-000000000002";
    static final String TOKEN = "synthetic-token-000000000001";

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry registry) {
        registry.add("DB_URL", () -> Environment.url("platform_db"));
        registry.add("DB_USER", () -> "platform_core_app");
        registry.add("DB_PASSWORD", () -> Environment.PASSWORD);
        registry.add("OIDC_ISSUER", () -> Environment.ISSUER);
        registry.add("OIDC_JWK_SET_URI", () -> Environment.identity("/jwks").toString());
        registry.add("ZANGAR_CORE_CLIENTS", () -> "svc-home=home,svc-beauty=beauty,svc-other=other");
        registry.add("zangar.core.identity.enabled", () -> "true");
        // For company membership, which holds a deletion open.
        registry.add("zangar.core.companies.enabled", () -> "true");
    }

    static final JdbcTemplate ADMIN =
            new JdbcTemplate(Environment.source("platform_db", Environment.POSTGRES.getUsername()));

    @Autowired
    Inbox inbox;

    @Autowired
    JdbcTemplate app;

    @LocalServerPort
    int port;

    private static long clock = System.currentTimeMillis();

    @BeforeEach
    void clean() {
        wipe();
    }

    static void wipe() {
        ADMIN.execute("TRUNCATE core.identity_record, core.identity_choice, core.identity_consent_evidence, "
                + "core.identity_erasure_ack, core.identity_erasure, core.global_inbox, core.global_source_version, "
                + "core.global_state, core.global_stream, public.global_entity_copy, "
                + "core.identity_erasure_request, core.identity_erasure_answer, core.company, core.company_profile, "
                + "core.company_import, core.company_import_item, core.company_audit CASCADE");
    }

    static ObjectNode json() {
        return Json.MAPPER.createObjectNode();
    }

    static ObjectNode person(String subject, Instant changedAt) {
        return json().put("subject", subject).put("changedAt", changedAt.toString());
    }

    static ObjectNode profile(String subject, String name, Instant at) {
        return person(subject, at).put("displayName", name);
    }

    static ObjectNode address(String subject, String street, Instant at) {
        return person(subject, at).put("street", street);
    }

    static ObjectNode device(String subject, String installation, String token, Instant at) {
        return person(subject, at).put("app", "client").put("installationId", installation).put("token", token)
                .put("platform", "android").put("locale", "ru");
    }

    static ObjectNode consent(String subject, String audience, boolean allowed, Instant actAt) {
        ObjectNode node = json().put("subject", subject).put("audience", audience).put("channel", "push")
                .put("allowed", allowed);
        return actAt == null ? node : node.put("actAt", actAt.toString());
    }

    static ObjectNode preference(String subject, String app, String setting, boolean allowed, Instant actAt) {
        ObjectNode node = json().put("subject", subject).put("app", app).put("setting", setting)
                .put("allowed", allowed);
        return actAt == null ? node : node.put("actAt", actAt.toString());
    }

    static Envelope event(String source, String type, String aggregate, String id, boolean deleted, JsonNode payload,
            Instant occurredAt) {
        return new Envelope(UUID.randomUUID(), source, type, 1, aggregate, id, ++clock, occurredAt, null, deleted,
                payload);
    }

    Delivery.Result send(String source, String type, String aggregate, String id, JsonNode payload) {
        return inbox.receive(source, event(source, type, aggregate, id, false, payload, Instant.now()));
    }

    Delivery.Status state(String source, String kind, String id, JsonNode payload) {
        return send(source, "identity." + kind + ".state", kind, id, payload).status();
    }

    Delivery.Status gone(String source, String kind, String id) {
        return inbox.receive(source, event(source, "identity." + kind + ".state", kind, id, true, json(),
                Instant.now())).status();
    }

    Delivery.Status consents(String source, JsonNode payload) {
        return send(source, "identity.consent.recorded", "consent", payload.get("subject").asString(), payload)
                .status();
    }

    Delivery.Status prefers(String source, JsonNode payload) {
        return send(source, "identity.preference.recorded", "preference", payload.get("subject").asString(), payload)
                .status();
    }

    Delivery.Result accountErased(String source, String subject) {
        return send(source, "identity.account.erased", "account", subject, json().put("subject", subject));
    }

    Delivery.Result acknowledged(String source, String subject) {
        return send(source, "identity.erasure.acknowledged", "erasure", subject, json().put("subject", subject));
    }

    Delivery.Status cleared(String source, String subject) {
        return send(source, "identity.erasure.cleared", "erasure", subject, json().put("subject", subject)).status();
    }

    Delivery.Status blocked(String source, String subject, String reason, Instant at) {
        return inbox.receive(source, event(source, "identity.erasure.blocked", "erasure", subject, false,
                json().put("subject", subject).put("reason", reason), at)).status();
    }

    /** Both domains have purged the person themselves and say so. */
    void erasedEverywhere(String subject) {
        assertThat(accountErased("home", subject).status()).isEqualTo(Delivery.Status.APPLIED);
        assertThat(accountErased("beauty", subject).status()).isEqualTo(Delivery.Status.APPLIED);
    }

    /** What one domain reads: the payload of an aggregate, or null when it is absent or a tombstone. */
    JsonNode publishedTo(String domain, String aggregate, String id) {
        List<String> rows = app.queryForList("SELECT payload::text FROM global_state WHERE stream = ? "
                + "AND aggregate_type = ? AND aggregate_id = ? AND NOT deleted", String.class, "identity-" + domain,
                aggregate, id);
        return rows.isEmpty() ? null : Json.parse(rows.getFirst());
    }

    /** The view of a domain that has to do with the person (Home first). */
    JsonNode published(String aggregate, String id) {
        if (aggregate.equals("account")) {
            boolean home = app.queryForObject("SELECT EXISTS (SELECT 1 FROM identity_record WHERE source = 'home' "
                    + "AND subject = ?) OR EXISTS (SELECT 1 FROM identity_choice WHERE source = 'home' "
                    + "AND subject = ?)", Boolean.class, id, id);
            return publishedTo(home ? "home" : "beauty", aggregate, id);
        }
        JsonNode home = publishedTo("home", aggregate, id);
        return home != null ? home : publishedTo("beauty", aggregate, id);
    }

    JsonNode account(String subject) {
        return published("account", subject);
    }

    /** Publications so far on all identity streams. */
    long head() {
        return app.queryForObject("SELECT coalesce(sum(head), 0) FROM global_stream WHERE stream LIKE 'identity-%'",
                Long.class);
    }

    static int count(String table) {
        return ADMIN.queryForObject("SELECT count(*) FROM " + table, Integer.class);
    }
}
