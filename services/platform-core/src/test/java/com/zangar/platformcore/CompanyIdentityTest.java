package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.consumer.ProjectionSync;
import com.zangar.globaldata.http.HttpPlatform;
import com.zangar.platformcore.cities.domain.City;
import java.net.URI;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;

class CompanyIdentityTest extends ModuleTest {
    private static final String NAME = "Same Name";
    /** The same partner id in both domains, to prove that an id is not a match either. */
    private static final UUID SHARED_ID = UUID.fromString("00000000-0000-4000-8000-0000000000aa");
    private static final UUID HOME_ID = UUID.fromString("00000000-0000-4000-8000-0000000000b1");
    private static final UUID BEAUTY_ID = UUID.fromString("00000000-0000-4000-8000-0000000000c1");

    private long version = 1;

    @BeforeEach
    void fixtures() {
        for (String name : List.of("home", "beauty")) {
            JdbcTemplate db = domain(name);
            // A fixture reset, not application behaviour: the cascade reaches Home's append-only histories, whose
            // guards refuse TRUNCATE. One statement, so the setting and the truncate share a connection.
            db.execute("SET session_replication_role = replica; TRUNCATE partner CASCADE; SET session_replication_role = origin");
            UUID own = name.equals("home") ? HOME_ID : BEAUTY_ID;
            for (UUID id : List.of(own, SHARED_ID)) {
                db.update("INSERT INTO partner (id, name, city) VALUES (?, ?, 'almaty')", id, NAME);
            }
            db.update("INSERT INTO partner_member (subject, partner_id) VALUES (?, ?)", name + "-owner", own);
        }
    }

    private String export(String domain) throws Exception {
        return export(domain + "_db", "export-" + domain + "-companies.sql",
                "after=00000000-0000-0000-0000-000000000000");
    }

    private void importBoth() throws Exception {
        ok("POST", "company-imports", export("home"));
        ok("POST", "company-imports", export("beauty"));
    }

    private String companyOf(String domain, UUID profileId) {
        return core.queryForObject("SELECT company_id::text FROM core.company_profile WHERE domain = ? AND "
                + "profile_id = ?", String.class, domain, profileId);
    }

    private JsonNode company(String id) throws Exception {
        return ok("GET", "companies/" + id, null);
    }

    private Map<String, Object> link(String domain, UUID profileId) {
        return Map.of("domain", domain, "profileId", profileId, "expectedCompanyId", companyOf(domain, profileId),
                "reason", "verified by the operator");
    }

    private Delivery.Result report(String domain, UUID profileId, String name, String... members) throws Exception {
        var payload = Json.MAPPER.createObjectNode().put("name", name).put("citySlug", "astana").put("active", true);
        var list = payload.putArray("members");
        List.of(members).forEach(list::add);
        return send(domain, profileId, false, payload);
    }

    private Delivery.Result send(String domain, UUID profileId, boolean deleted, JsonNode payload) throws Exception {
        Envelope event = new Envelope(UUID.randomUUID(), domain, "companies.profile.changed", 1, "company_profile",
                profileId.toString(), version++, Instant.now(), null, deleted, payload);
        return new HttpPlatform(URI.create("http://127.0.0.1:" + port),
                () -> Environment.serviceToken("svc-" + domain), Duration.ofSeconds(10)).send(List.of(event))
                .getFirst();
    }

    @Test
    void equalNamesAndIdsNeverMergeCompanies() throws Exception {
        importBoth();
        assertThat(ok("GET", "companies", null)).hasSize(4);
        assertThat(companyOf("home", SHARED_ID)).isEqualTo(SHARED_ID.toString());
        assertThat(companyOf("beauty", SHARED_ID)).isNotEqualTo(SHARED_ID.toString());
        // Domain identifiers are kept as they were, and the city key is the common one.
        assertThat(core.queryForList("SELECT DISTINCT city_id::text FROM core.company_profile", String.class))
                .containsExactly(City.idOf("almaty").toString());
    }

    @Test
    void theImportIsIdempotentAndReconciled() throws Exception {
        importBoth();
        long head = head();
        JsonNode again = ok("POST", "company-imports", export("home"));
        assertThat(again.path("unchanged").asInt()).isEqualTo(2);
        assertThat(again.path("created").asInt()).isZero();
        assertThat(head()).isEqualTo(head);
        assertThat(ok("POST", "company-imports/verify", export("home")).path("matching").asInt()).isEqualTo(2);
        String tampered = export("home").replace("home-owner", "intruder");
        assertThat(refused("POST", "company-imports", tampered, 400)).isEqualTo("validation_failed");
    }

    @Test
    void linkingIsExplicitAuditedAndReversible() throws Exception {
        importBoth();
        String target = companyOf("home", HOME_ID);
        String source = companyOf("beauty", BEAUTY_ID);
        Map<String, Object> link = link("beauty", BEAUTY_ID);
        assertThat(call("POST", "/api/v1/control/companies/" + target + "/links", operator(), link).status())
                .isEqualTo(403);
        assertThat(call("GET", "/api/v1/control/companies", operator(), null).status()).isEqualTo(403);
        assertThat(refused("POST", "companies/" + target + "/links",
                Map.of("domain", "beauty", "profileId", BEAUTY_ID, "expectedCompanyId", source), 400))
                .isEqualTo("validation_failed");

        JsonNode linked = ok("POST", "companies/" + target + "/links", link);
        assertThat(linked.path("profiles").values().stream().map(p -> p.path("domain").asString()))
                .containsExactly("beauty", "home");
        assertThat(company(source).path("status").asString()).isEqualTo("MERGED");
        assertThat(company(source).path("mergedInto").asString()).isEqualTo(target);
        // Asked again: nothing changes and nothing is audited twice.
        ok("POST", "companies/" + target + "/links", link);
        assertThat(ok("GET", "companies/" + target + "/audit", null).values().stream()
                .map(e -> e.path("action").asString() + " " + e.path("actor").asString()))
                .containsExactly("company.link subject-admin");
        assertThat(refused("POST", "companies/" + companyOf("home", SHARED_ID) + "/links",
                Map.of("domain", "beauty", "profileId", BEAUTY_ID, "expectedCompanyId", source, "reason", "r"), 409))
                .isEqualTo("stale_version");
        assertThat(refused("POST", "companies/" + source + "/links", link("home", SHARED_ID), 409))
                .isEqualTo("company_not_active");

        ProjectionSync sync = projection("companies", "svc-beauty");
        sync.pull();
        assertThat(copy("companies")).anySatisfy(s -> assertThat(s).contains("\"mergedInto\":\"" + target + "\""))
                .anySatisfy(s -> assertThat(s).contains(HOME_ID.toString(), BEAUTY_ID.toString()))
                // Identity only: no members and no business data of a domain.
                .allSatisfy(s -> assertThat(s).doesNotContain("owner", "members", "city"));

        ok("POST", "company-unlinks", Map.of("domain", "beauty", "profileId", BEAUTY_ID, "reason", "mistake"));
        assertThat(companyOf("beauty", BEAUTY_ID)).isEqualTo(source);
        assertThat(company(source).path("status").asString()).isEqualTo("ACTIVE");
        assertThat(company(target).path("profiles")).hasSize(1);
        assertThatThrownBy(() -> core.update("UPDATE core.company_audit SET reason = 'x'"))
                .hasMessageContaining("append-only");
    }

    @Test
    void deactivationAndRenamingArePublishedAndSurviveDomainUpdates() throws Exception {
        importBoth();
        String id = companyOf("home", HOME_ID);
        ProjectionSync sync = projection("companies", "svc-home");
        ok("PUT", "companies/" + id, Map.of("name", "Operator Name", "version", company(id).path("version").asInt()));
        assertThat(refused("PUT", "companies/" + id, Map.of("name", "Late", "version", 1), 409))
                .isEqualTo("stale_version");
        ok("POST", "companies/" + id + "/deactivate", Map.of("reason", "complaint"));
        assertThat(report("home", HOME_ID, "Domain Name", "home-owner").status())
                .isEqualTo(Delivery.Status.APPLIED);
        sync.pull();
        assertThat(copy("companies")).anySatisfy(s -> assertThat(s).contains("DEACTIVATED", "Operator Name"));
        assertThat(refused("POST", "companies/" + id + "/links", link("beauty", BEAUTY_ID), 409))
                .isEqualTo("company_not_active");
        ok("POST", "companies/" + id + "/activate", Map.of("reason", "resolved"));
        sync.pull();
        assertThat(copy("companies")).anySatisfy(s -> assertThat(s).contains("ACTIVE", "Operator Name"));
    }

    @Test
    void theChannelKeepsProfilesCurrentAndAnImportDoesNotOverwriteThem() throws Exception {
        UUID created = UUID.randomUUID();
        assertThat(report("home", HOME_ID, "Reported", "home-owner").status()).isEqualTo(Delivery.Status.APPLIED);
        assertThat(report("home", created, "Second").status()).isEqualTo(Delivery.Status.APPLIED);
        assertThat(companyOf("home", created)).isEqualTo(created.toString());
        JsonNode report = ok("POST", "company-imports", export("home"));
        assertThat(report.path("kept").asInt()).isEqualTo(1);
        assertThat(report.path("created").asInt()).isEqualTo(1);
        assertThat(company(companyOf("home", HOME_ID)).path("name").asString()).isEqualTo("Reported");
        assertThat(send("home", HOME_ID, false, Json.MAPPER.createObjectNode()).code()).isEqualTo("invalid_payload");
        ProjectionSync sync = projection("companies", "svc-home");
        sync.pull();
        assertThat(copy("companies")).hasSize(3);
        new JdbcTemplate(Environment.source("domain_db", Environment.POSTGRES.getUsername()))
                .update("UPDATE companies_copy SET state = 'corrupted'");
        sync.resync();
        sync.pull();
        assertThat(copy("companies")).hasSize(3).noneMatch("corrupted"::equals);
    }

    @Test
    void erasureRemovesTheDataIsFinalAndReachesConsumers() throws Exception {
        report("home", HOME_ID, "Erase Me Person", "person-1", "person-2");
        ok("POST", "company-imports", export("beauty"));
        String id = companyOf("home", HOME_ID);
        ProjectionSync sync = projection("companies", "svc-home");
        sync.pull();
        assertThat(copy("companies")).anySatisfy(s -> assertThat(s).contains("Erase Me Person"));

        assertThat(send("home", HOME_ID, true, Json.MAPPER.createObjectNode()).status())
                .isEqualTo(Delivery.Status.APPLIED);
        sync.pull();
        assertThat(copy("companies")).hasSize(2).noneMatch(s -> s.contains("Erase Me"));
        assertThat(company(id).path("status").asString()).isEqualTo("ERASED");
        for (String table : List.of("company", "company_profile", "company_import_item", "company_audit",
                "global_state", "global_inbox")) {
            assertThat(core.queryForList("SELECT t::text FROM core." + table + " t", String.class))
                    .noneMatch(row -> row.contains("Erase Me") || row.contains("person-1"));
        }
        assertThat(report("home", HOME_ID, "Back Again").code()).isEqualTo("profile_erased");
        // An erasure for a profile the platform never saw still blocks a stale export.
        UUID unseen = UUID.randomUUID();
        domain("home").update("INSERT INTO partner (id, name) VALUES (?, 'Stale Export')", unseen);
        send("home", unseen, true, Json.MAPPER.createObjectNode());
        assertThat(ok("POST", "company-imports", export("home")).path("erased").asInt()).isEqualTo(2);
        assertThat(core.queryForObject("SELECT count(*) FROM core.company_profile WHERE name = 'Stale Export'",
                Integer.class)).isZero();
    }

    @Test
    void anErasedPersonLeavesEveryMembershipAndRollbackValue() throws Exception {
        importBoth();
        // A second batch keeps the previous membership for rollback.
        domain("home").update("INSERT INTO partner_member (subject, partner_id) VALUES ('second', ?)", HOME_ID);
        String batch = ok("POST", "company-imports", export("home")).path("importId").asString();
        assertThat(ok("POST", "company-member-erasures", Map.of("subject", "home-owner")).path("profiles").asInt())
                .isEqualTo(1);
        for (String table : List.of("company_profile", "company_import_item", "company_audit", "global_state")) {
            assertThat(core.queryForList("SELECT t::text FROM core." + table + " t", String.class))
                    .noneMatch(row -> row.contains("home-owner"));
        }
        assertThat(ok("POST", "company-imports/" + batch + "/rollback", null).path("reverted").asInt()).isZero();
    }

    @Test
    void anImportRollsBackExceptWhereSomethingHappenedSince() throws Exception {
        String first = ok("POST", "company-imports", export("home")).path("importId").asString();
        ok("POST", "company-imports", export("beauty"));
        domain("home").update("UPDATE partner SET name = 'Renamed' WHERE id = ?", HOME_ID);
        String second = ok("POST", "company-imports", export("home")).path("importId").asString();
        ProjectionSync sync = projection("companies", "svc-home");
        sync.pull();

        assertThat(ok("POST", "company-imports/" + second + "/rollback", null).path("reverted").asInt())
                .isEqualTo(1);
        assertThat(company(companyOf("home", HOME_ID)).path("name").asString()).isEqualTo(NAME);
        assertThat(ok("POST", "company-imports/" + second + "/rollback", null).path("reverted").asInt()).isZero();

        // HOME_ID was rewritten by the second batch and its rollback; SHARED_ID gets linked. Neither is the first's.
        ok("POST", "companies/" + companyOf("beauty", BEAUTY_ID) + "/links", link("home", SHARED_ID));
        JsonNode rollback = ok("POST", "company-imports/" + first + "/rollback", null);
        assertThat(rollback.path("kept").asInt()).isEqualTo(2);

        String beauty = core.queryForObject("SELECT id::text FROM core.company_import WHERE source = 'beauty'",
                String.class);
        assertThat(ok("POST", "company-imports/" + beauty + "/rollback", null).path("reverted").asInt())
                .isEqualTo(2);
        sync.pull();
        assertThat(copy("companies")).noneMatch(s -> s.contains("\"profileId\":\"" + BEAUTY_ID));
        // Withdrawn, not erased: the same export brings the profiles back.
        assertThat(ok("POST", "company-imports", export("beauty")).path("created").asInt()).isEqualTo(2);
    }

    private long head() {
        return core.queryForObject("SELECT head FROM core.global_stream WHERE stream = 'companies'", Long.class);
    }
}
