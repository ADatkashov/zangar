package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.consumer.ProjectionHandler;
import com.zangar.globaldata.consumer.ProjectionSync;
import com.zangar.globaldata.http.HttpPlatform;
import com.zangar.globaldata.producer.Outbox;
import com.zangar.globaldata.producer.OutboxRelay;
import com.zangar.platformcore.identity.application.Retention;
import com.zangar.platformcore.identity.infrastructure.ChoiceStore;
import com.zangar.platformcore.identity.infrastructure.ErasureStore;
import com.zangar.platformcore.identity.infrastructure.RecordStore;
import io.micrometer.core.instrument.MeterRegistry;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.transaction.support.TransactionTemplate;
import tools.jackson.databind.JsonNode;

/** Deletion, withdrawal propagation, retention, recovery and reconciliation. */
class IdentityErasureTest extends IdentityFixture {
    @Autowired
    MeterRegistry meters;

    @Autowired
    Retention retention;

    @Autowired
    RecordStore records;

    @Autowired
    ChoiceStore choices;

    @Autowired
    ErasureStore erasures;

    @Autowired
    com.zangar.platformcore.identity.application.Erasure erasure;

    @Autowired
    TransactionTemplate transaction;

    private void everythingAbout(String subject, String installation) {
        state("home", "profile", subject, profile(subject, "Name of " + subject, T1));
        state("home", "address", installation, address(subject, "Street of " + subject, T1));
        state("beauty", "operator", subject, person(subject, T1).put("displayName", "Op").put("role", "support")
                .put("active", true));
        state("home", "device", "client:" + installation, device(subject, installation, "token-of-" + subject
                + "-0000000000", T1));
        state("home", "delivery_pref", subject + ":CLIENT", person(subject, T1).put("audience", "CLIENT")
                .put("quietStartMinute", 1).put("quietEndMinute", 2).put("maxPerWeek", 3));
        consents("home", consent(subject, "CLIENT", true, T1));
        prefers("beauty", preference(subject, "client", "push", false, T2));
    }

    /** Rows as GlobalCopy writes them; the runtime role cannot do this itself. */
    private static void stagingCopy(String table, String key, String column, String subject, int ageDays) {
        ADMIN.update("INSERT INTO public.global_entity_copy (source_domain, table_name, row_key, doc, copied_at) "
                        + "VALUES ('home', ?, jsonb_build_array(?), jsonb_build_object(?, ?), "
                        + "current_timestamp - ? * interval '1 day')", table, key, column, subject, ageDays);
    }

    private static List<String> copied() {
        return ADMIN.queryForList("SELECT table_name || ':' || (row_key ->> 0) FROM public.global_entity_copy "
                + "ORDER BY 1", String.class);
    }

    private String everythingStored() {
        return ADMIN.queryForList("""
                SELECT r::text FROM core.identity_record r
                UNION ALL SELECT c::text FROM core.identity_choice c
                UNION ALL SELECT e::text FROM core.identity_consent_evidence e
                UNION ALL SELECT s.payload::text FROM core.global_state s
                UNION ALL SELECT d.doc::text FROM public.global_entity_copy d""", String.class).toString();
    }

    @Test
    void erasureReachesEveryTableProjectionAndCopyAndStaysErased() {
        everythingAbout(ALICE, PHONE_1);
        everythingAbout(BORIS, PHONE_2);
        stagingCopy("user_profile", "a", "subject", ALICE, 0);
        stagingCopy("user_address", "a", "owner_subject", ALICE, 0);
        stagingCopy("user_profile", "b", "subject", BORIS, 0);

        erasedEverywhere(ALICE);

        assertThat(account(ALICE)).isNull();
        assertThat(published("address", "home:" + PHONE_1)).isNull();
        assertThat(published("device", "client:" + PHONE_1)).isNull();
        assertThat(account(BORIS)).isNotNull();
        assertThat(published("address", "home:" + PHONE_2)).isNotNull();
        assertThat(copied()).containsExactly("user_profile:b");
        // Only the pseudonymous account id of the tombstone remains; no name, street, token or subject in any row.
        assertThat(everythingStored()).doesNotContain(ALICE).contains(BORIS);
        assertThat(ADMIN.queryForList("SELECT granted FROM core.identity_consent_evidence", Boolean.class))
                .containsExactly(true);
        assertThat(erasures.residual()).isZero();

        // Late, repeated and re-synchronised events bring nothing back, and are not left in any dead letter.
        long head = head();
        everythingAbout(ALICE, PHONE_1);
        stagingCopy("user_profile", "a", "subject", ALICE, 0);
        assertThat(accountErased("home", ALICE).status()).isEqualTo(Delivery.Status.APPLIED);
        assertThat(count("core.identity_erasure_request")).isZero();
        retention.enforce();
        assertThat(account(ALICE)).isNull();
        assertThat(head()).isEqualTo(head);
        assertThat(copied()).containsExactly("user_profile:b");
        assertThat(everythingStored()).doesNotContain(ALICE);
    }

    @Test
    void theSameDeletionDeliveredConcurrentlyIsExecutedOnce() throws Exception {
        everythingAbout(ALICE, PHONE_1);
        List<Envelope> events = List.of("home", "beauty").stream().map(source -> event(source,
                "identity.account.erased", "account", ALICE, false, json().put("subject", ALICE), T3)).toList();
        var start = new java.util.concurrent.CountDownLatch(1);
        List<Delivery.Result> results = java.util.Collections.synchronizedList(new java.util.ArrayList<>());
        try (var pool = java.util.concurrent.Executors.newFixedThreadPool(4)) {
            var workers = new java.util.ArrayList<java.util.concurrent.Future<?>>();
            for (int i = 0; i < 4; i++) {
                Envelope erased = events.get(i % 2);
                workers.add(pool.submit(() -> {
                    start.await();
                    results.add(inbox.receive(erased.source(), erased));
                    return null;
                }));
            }
            start.countDown();
            for (var worker : workers) {
                worker.get();
            }
        }
        // A loser of the race may be told to try again; each domain's event is applied exactly once.
        events.forEach(event -> inbox.receive(event.source(), event));
        assertThat(results).filteredOn(r -> r.status() == Delivery.Status.APPLIED)
                .extracting(Delivery.Result::eventId).doesNotHaveDuplicates();
        assertThat(count("core.identity_erasure")).isOne();
        assertThat(count("core.identity_erasure_ack")).isEqualTo(2);
        assertThat(count("core.identity_erasure_request")).isZero();
        assertThat(account(ALICE)).isNull();
    }

    @Test
    void erasingTheLaterOwnerOfADeviceDoesNotHandItBackToTheEarlierOne() {
        state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1));
        state("beauty", "device", "client:" + PHONE_1, device(BORIS, PHONE_1, TOKEN, T2));
        state("home", "device", "client:" + PHONE_2, device(ALICE, PHONE_2, TOKEN, T1));
        erasedEverywhere(BORIS);
        assertThat(published("device", "client:" + PHONE_1)).isNull();
        assertThat(published("device", "client:" + PHONE_2)).isNull();
        assertThat(everythingStored()).doesNotContain(BORIS);
        // A later sign-in on that installation registers as usual.
        state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T3));
        assertThat(published("device", "client:" + PHONE_1).path("subject").asString()).isEqualTo(ALICE);
    }

    private double gauge(String name) {
        return meters.get("zangar.identity.erasure." + name).gauge().value();
    }

    private JsonNode pending(String domain, String subject) {
        return publishedTo(domain, "erasure", subject);
    }

    private String requestState() {
        return ADMIN.queryForObject("SELECT waiting_for || '|' || blocked_by FROM core.identity_erasure_request",
                String.class);
    }

    @Test
    void oneDomainsRequestAloneErasesNothingAndSaysSo() {
        state("home", "profile", ALICE, profile(ALICE, "Name", T1));
        state("beauty", "address", PHONE_1, address(ALICE, "Synthetic street 1", T1));

        assertThat(accountErased("home", ALICE).status()).isEqualTo(Delivery.Status.APPLIED);

        assertThat(account(ALICE).path("profile").path("displayName").asString()).isEqualTo("Name");
        assertThat(published("address", "beauty:" + PHONE_1)).isNotNull();
        assertThat(erasures.erased(ALICE)).isFalse();
        assertThat(requestState()).isEqualTo("beauty|");
        assertThat(gauge("pending")).isEqualTo(1);
        for (String domain : List.of("home", "beauty")) {
            assertThat(pending(domain, ALICE).path("state").asString()).isEqualTo("PENDING");
        }
        // Repeating the request changes nothing.
        long head = head();
        accountErased("home", ALICE);
        assertThat(head()).isEqualTo(head);

        assertThat(cleared("beauty", ALICE)).isEqualTo(Delivery.Status.APPLIED);
        assertThat(account(ALICE)).isNull();
        assertThat(published("address", "beauty:" + PHONE_1)).isNull();
        assertThat(pending("home", ALICE)).isNull();
        assertThat(gauge("pending")).isZero();
        assertThat(count("core.identity_erasure_request")).isZero();
        assertThat(count("core.identity_erasure_answer")).isZero();
        // Home purged before asking; Beauty only cleared and still has to confirm its purge.
        assertThat(gauge("unacknowledged")).isEqualTo(1);
        assertThat(acknowledged("beauty", ALICE).status()).isEqualTo(Delivery.Status.APPLIED);
        assertThat(gauge("unacknowledged")).isZero();
        Delivery.Result unknown = acknowledged("beauty", BORIS);
        assertThat(unknown.code()).isEqualTo("unknown_erasure");
        assertThat(unknown.retryable()).isTrue();
        assertThat(send("beauty", "identity.erasure.cleared", "erasure", BORIS, json().put("subject", BORIS)).code())
                .isEqualTo("unknown_erasure");
    }

    @Test
    void aRoleHeldInAnotherDomainKeepsTheDeletionOpenEvenIfThatDomainClearedIt() {
        state("home", "profile", ALICE, profile(ALICE, "Name", T1));
        state("beauty", "operator", ALICE, person(ALICE, T1).put("displayName", "Op").put("role", "support")
                .put("active", true));
        accountErased("home", ALICE);
        cleared("beauty", ALICE);

        assertThat(account(ALICE)).isNotNull();
        assertThat(erasures.erased(ALICE)).isFalse();
        assertThat(requestState()).isEqualTo("|beauty");
        assertThat(gauge("blocked")).isEqualTo(1);

        // The role ends: the request that was waiting is carried out.
        state("beauty", "operator", ALICE, person(ALICE, T2).put("displayName", "Op").put("role", "support")
                .put("active", false));
        assertThat(erasures.erased(ALICE)).isTrue();
        assertThat(account(ALICE)).isNull();
        assertThat(gauge("blocked")).isZero();
    }

    @Test
    void aDomainCanRefuseForNowAndTheNewestAnswerCounts() {
        state("home", "profile", ALICE, profile(ALICE, "Name", T1));
        accountErased("home", ALICE);
        Instant now = Instant.now();
        assertThat(blocked("beauty", ALICE, "active_appointment", now)).isEqualTo(Delivery.Status.APPLIED);
        assertThat(requestState()).isEqualTo("|beauty");
        // An older clearance arriving late does not override the refusal.
        inbox.receive("beauty", event("beauty", "identity.erasure.cleared", "erasure", ALICE, false,
                json().put("subject", ALICE), now.minusSeconds(60)));
        assertThat(erasures.erased(ALICE)).isFalse();
        assertThat(send("beauty", "identity.erasure.blocked", "erasure", ALICE,
                json().put("subject", ALICE).put("reason", "Not A Code")).code()).isEqualTo("invalid_payload");

        inbox.receive("beauty", event("beauty", "identity.erasure.cleared", "erasure", ALICE, false,
                json().put("subject", ALICE), now.plusSeconds(60)));
        assertThat(erasures.erased(ALICE)).isTrue();
        assertThat(account(ALICE)).isNull();
    }

    @Test
    void companyMembershipHoldsADeletionAndEndsWithIt() {
        String profileId = "50000000-0000-0000-0000-000000000000";
        var company = json().put("name", "Synthetic Company").put("citySlug", "almaty").put("active", true);
        company.putArray("members").add(ALICE).add(BORIS);
        assertThat(send("beauty", "companies.profile.changed", "company_profile", profileId, company).status())
                .isEqualTo(Delivery.Status.APPLIED);
        state("home", "profile", ALICE, profile(ALICE, "Name", T1));
        accountErased("home", ALICE);
        cleared("beauty", ALICE);
        assertThat(requestState()).isEqualTo("|beauty");

        // Beauty purges the person itself: the membership no longer blocks, and the platform removes it.
        accountErased("beauty", ALICE);
        assertThat(erasures.erased(ALICE)).isTrue();
        assertThat(ADMIN.queryForList("SELECT unnest(members) FROM core.company_profile", String.class))
                .containsExactly(BORIS);
    }

    @Test
    void anObstacleThatGoesWithoutAnIdentityEventIsNoticedLater() {
        state("home", "profile", ALICE, profile(ALICE, "Name", T1));
        accountErased("home", ALICE);
        ADMIN.update("INSERT INTO core.identity_erasure_answer (subject_hash, domain, answer, answered_at) "
                + "SELECT subject_hash, 'beauty', 'cleared', current_timestamp FROM core.identity_erasure_request");
        transaction.executeWithoutResult(t -> erasure.reconsiderAll());
        assertThat(erasures.erased(ALICE)).isTrue();
    }

    @Test
    void eachDomainReceivesOnlyWhatItNeedsButEveryWithdrawalAndErasure() throws Exception {
        state("home", "profile", ALICE, profile(ALICE, "Name", T1).put("avatarKey", "home/avatar"));
        state("home", "address", PHONE_1, address(ALICE, "Synthetic street 1", T1));
        state("home", "operator", ALICE, person(ALICE, T1).put("displayName", "Op").put("role", "super_admin")
                .put("active", false));
        state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1));
        consents("home", consent(ALICE, "CLIENT", true, T1));
        // Beauty has nothing to do with Alice: nothing about her is published to it.
        assertThat(publishedTo("beauty", "account", ALICE)).isNull();
        assertThat(publishedTo("beauty", "address", "home:" + PHONE_1)).isNull();
        assertThat(publishedTo("beauty", "device", "client:" + PHONE_1)).isNull();
        assertThat(publishedTo("home", "account", ALICE).path("profile").path("avatarKey").asString())
                .isEqualTo("home/avatar");

        // A withdrawal reaches it all the same, and only that.
        consents("home", consent(ALICE, "CLIENT", false, T2));
        assertThat(publishedTo("beauty", "account", ALICE).toString())
                .isEqualTo("{\"marketing\":{\"CLIENT\":{\"push\":false}}}");

        // Once Beauty has to do with her it gets the shared profile, but no Home address, role or storage key.
        state("beauty", "device", "client:" + PHONE_2, device(ALICE, PHONE_2, "synthetic-token-000000000002", T1));
        JsonNode beauty = publishedTo("beauty", "account", ALICE);
        assertThat(beauty.path("profile").path("displayName").asString()).isEqualTo("Name");
        assertThat(beauty.path("profile").has("avatarKey")).isFalse();
        assertThat(beauty.has("operatorRoles")).isFalse();
        assertThat(publishedTo("home", "account", ALICE).path("operatorRoles").has("home")).isTrue();
        assertThat(publishedTo("beauty", "device", "client:" + PHONE_1)).isNull();
        assertThat(publishedTo("beauty", "device", "client:" + PHONE_2)).isNotNull();
        assertThat(publishedTo("home", "device", "client:" + PHONE_2)).isNull();

        // Ending the relationship takes the profile back without telling the domain to erase the person.
        gone("beauty", "device", "client:" + PHONE_2);
        assertThat(publishedTo("beauty", "account", ALICE).has("profile")).isFalse();
        assertThat(publishedTo("beauty", "account", ALICE).path("marketing").path("CLIENT").path("push").asBoolean(true))
                .isFalse();

        for (String[] read : new String[][] {{"svc-beauty", "identity-home"}, {"svc-home", "identity-beauty"}}) {
            assertThatThrownBy(() -> as(read[0]).read(read[1], 0, 10, false)).isInstanceOf(Exception.class);
        }

        accountErased("home", ALICE);
        cleared("beauty", ALICE);
        for (String domain : List.of("home", "beauty")) {
            assertThat(app.queryForObject("SELECT deleted FROM global_state WHERE stream = ? AND aggregate_type = "
                    + "'account' AND aggregate_id = ?", Boolean.class, "identity-" + domain, ALICE)).isTrue();
        }
    }

    private HttpPlatform as(String client) {
        return new HttpPlatform(URI.create("http://127.0.0.1:" + port), () -> Environment.serviceToken(client),
                Duration.ofSeconds(10));
    }

    /** Domain database, outbox, HTTP, platform, stream and a projection back in the domain database. */
    @Test
    void withdrawalAndErasureTravelFromADomainToAProjection() throws Exception {
        var domainSource = Environment.source("domain_db", Environment.POSTGRES.getUsername());
        JdbcTemplate domain = new JdbcTemplate(domainSource);
        domain.execute("CREATE TABLE IF NOT EXISTS identity_copy (kind text, id text, doc jsonb, "
                + "PRIMARY KEY (kind, id))");
        domain.execute("TRUNCATE identity_copy, global_outbox, global_aggregate_version, global_projection, "
                + "global_cursor");
        Outbox outbox = new Outbox("home", domainSource);
        TransactionTemplate tx = new TransactionTemplate(new DataSourceTransactionManager(domainSource));
        OutboxRelay relay = new OutboxRelay(domainSource, as("svc-home"), OutboxRelay.Settings.defaults(),
                new SimpleMeterRegistry());
        ProjectionSync sync = new ProjectionSync(domainSource, as("svc-home"), new ProjectionHandler() {
            @Override
            public String stream() {
                return "identity-home";
            }

            @Override
            public void upsert(Envelope state, JdbcTemplate jdbc) {
                jdbc.update("INSERT INTO identity_copy VALUES (?, ?, ?::jsonb) ON CONFLICT (kind, id) DO UPDATE "
                        + "SET doc = excluded.doc", state.aggregateType(), state.aggregateId(),
                        state.payload().toString());
            }

            @Override
            public void remove(String type, String id, JdbcTemplate jdbc) {
                jdbc.update("DELETE FROM identity_copy WHERE kind = ? AND id = ?", type, id);
                if (type.equals("account")) {
                    // The account tombstone takes everything of that person with it.
                    jdbc.update("DELETE FROM identity_copy WHERE doc ->> 'subject' = ?", id);
                }
            }
        }, 2, new SimpleMeterRegistry());
        java.util.function.BiConsumer<String, Outbox.Change> write = (ignored, change) ->
                tx.executeWithoutResult(t -> outbox.append(change));

        write.accept("", Outbox.Change.of("identity.profile.state", "profile", ALICE, profile(ALICE, "Name", T1)));
        write.accept("", Outbox.Change.of("identity.address.state", "address", PHONE_1,
                address(ALICE, "Synthetic street 1", T1)));
        write.accept("", Outbox.Change.of("identity.consent.recorded", "consent", ALICE,
                consent(ALICE, "CLIENT", true, T1)));
        assertThat(relay.drain()).isEqualTo(3);
        sync.pull();
        String marketing = "SELECT doc -> 'marketing' -> 'CLIENT' ->> 'push' FROM identity_copy "
                + "WHERE kind = 'account'";
        assertThat(domain.queryForObject(marketing, String.class)).isEqualTo("true");

        write.accept("", Outbox.Change.of("identity.consent.recorded", "consent", ALICE,
                consent(ALICE, "CLIENT", false, T2)));
        relay.drain();
        sync.pull();
        assertThat(domain.queryForObject(marketing, String.class)).isEqualTo("false");

        write.accept("", Outbox.Change.of("identity.account.erased", "account", ALICE,
                json().put("subject", ALICE)));
        relay.drain();
        sync.pull();
        // Beauty has not answered yet: the projection keeps the person and shows that a deletion is pending.
        assertThat(domain.queryForList("SELECT kind FROM identity_copy ORDER BY kind", String.class))
                .contains("account", "erasure");
        cleared("beauty", ALICE);
        sync.pull();
        assertThat(domain.queryForObject("SELECT count(*) FROM identity_copy", Integer.class)).isZero();
        assertThat(domain.queryForObject("SELECT count(*) FROM global_outbox WHERE payload <> '{}'::jsonb",
                Integer.class)).isZero();

        // A consumer that is rebuilt from the snapshot learns of the erasure as well.
        sync.resync();
        sync.pull();
        assertThat(domain.queryForObject("SELECT count(*) FROM identity_copy", Integer.class)).isZero();
    }

    /** platform_db restored to before an erasure: the domain's replay erases again and consumers resynchronise. */
    @Test
    void anErasureIsReplayedAfterARestore() throws Exception {
        everythingAbout(ALICE, PHONE_1);
        psql("pg_dump -U " + Environment.POSTGRES.getUsername() + " -d platform_db -n core -Fc -f /tmp/before-erasure.dump");
        erasedEverywhere(ALICE);
        assertThat(account(ALICE)).isNull();

        psql("pg_restore -U " + Environment.POSTGRES.getUsername() + " -d platform_db --clean --if-exists --single-transaction "
                + "/tmp/before-erasure.dump");
        assertThat(account(ALICE)).as("the backup still holds the person").isNotNull();
        assertThat(erasures.erased(ALICE)).isFalse();

        erasedEverywhere(ALICE);
        ADMIN.execute("UPDATE core.global_stream SET epoch = gen_random_uuid()");
        assertThat(account(ALICE)).isNull();
        assertThat(everythingStored()).doesNotContain(ALICE);
    }

    private static void psql(String command) throws Exception {
        var result = Environment.POSTGRES.execInContainer("sh", "-c", command);
        assertThat(result.getExitCode()).as(result.getStderr()).isZero();
    }

    private Retention with(Duration evidence) {
        return new Retention(new Retention.Periods(Duration.ofDays(30), Duration.ofDays(30), evidence), records,
                choices, erasures, transaction, new SimpleMeterRegistry());
    }

    @Test
    void retentionExpiresWhatCanBeRebuiltAndKeepsEvidenceUntilAPeriodIsSet() {
        state("home", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1));
        state("beauty", "device", "client:" + PHONE_1, device(ALICE, PHONE_1, TOKEN, T1));
        gone("beauty", "device", "client:" + PHONE_1);
        everythingAbout(BORIS, PHONE_2);
        erasedEverywhere(BORIS);
        stagingCopy("user_profile", "old", "subject", ALICE, 31);
        stagingCopy("user_profile", "new", "subject", ALICE, 1);
        stagingCopy("city", "old", "slug", "almaty", 400);

        assertThat(with(null).enforce()).isEqualTo(new Retention.Report(0, 0, 1, 0));
        assertThat(copied()).containsExactly("city:old", "user_profile:new");

        ADMIN.update("UPDATE core.identity_record SET updated_at = current_timestamp - interval '31 days'");
        // The older row the removal was hiding goes with its marker, so it cannot return; the third row is the marker
        // the erasure left.
        assertThat(with(null).enforce().removedRecords()).isEqualTo(3);
        assertThat(published("device", "client:" + PHONE_1)).isNull();
        assertThat(count("core.identity_consent_evidence")).isEqualTo(1);
        assertThat(count("core.identity_erasure")).isEqualTo(1);
    }

    @Test
    void consentEvidenceExpiresOnlyAfterAConfiguredPeriod() {
        everythingAbout(ALICE, PHONE_1);
        erasedEverywhere(ALICE);
        ADMIN.update("INSERT INTO core.identity_consent_evidence (id, subject_hash, source, audience, channel, "
                + "granted, recorded_at, archived_at) SELECT -1, subject_hash, 'home', 'CLIENT', 'sms', true, "
                + "erased_at, current_timestamp - interval '400 days' FROM core.identity_erasure");
        assertThat(with(null).enforce().consentEvidence()).isZero();
        assertThat(with(Duration.ofDays(365)).enforce().consentEvidence()).isEqualTo(1);
        assertThatThrownBy(() -> with(Duration.ZERO)).isInstanceOf(IllegalStateException.class);
        assertThatThrownBy(() -> new Retention.Periods(Duration.ZERO, Duration.ofDays(1), null))
                .isInstanceOf(IllegalStateException.class);
    }

    private JsonNode reconcile(String path, String client, Object body) throws Exception {
        HttpRequest request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port
                        + "/internal/v1/identity/reconciliation/" + path))
                .header("Authorization", "Bearer " + Environment.serviceToken(client))
                .header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(body.toString())).build();
        HttpResponse<String> response = HttpClient.newHttpClient().send(request,
                HttpResponse.BodyHandlers.ofString());
        return response.statusCode() == 200 ? Json.parse(response.body())
                : json().put("status", response.statusCode());
    }

    @Test
    void reconciliationNamesEveryDifferenceAndShowsACallerOnlyItsOwnDomain() throws Exception {
        String[] ids = {"10000000-0000-0000-0000-000000000000", "20000000-0000-0000-0000-000000000000",
            "30000000-0000-0000-0000-000000000000", "40000000-0000-0000-0000-000000000000"};
        state("home", "address", ids[0], address(ALICE, "Same", T1));
        state("home", "address", ids[1], address(ALICE, "Platform text", T1));
        state("home", "address", ids[3], address(ALICE, "Only on the platform", T1));
        var page = json().put("kind", "ADDRESS").put("last", true);
        var entries = page.putArray("entries");
        String[] streets = {"Same", "Domain text", "Only in the domain"};
        for (int i = 0; i < 3; i++) {
            entries.addObject().put("id", ids[i]).set("payload", address(ALICE, streets[i], T1));
        }
        JsonNode diff = reconcile("records", "svc-home", page);
        assertThat(diff.path("different").toString()).isEqualTo("[\"" + ids[1] + "\"]");
        assertThat(diff.path("missing").toString()).isEqualTo("[\"" + ids[2] + "\"]");
        assertThat(diff.path("extra").toString()).isEqualTo("[\"" + ids[3] + "\"]");
        assertThat(reconcile("records", "svc-beauty", page).path("missing").size()).isEqualTo(3);
        assertThat(reconcile("records", "svc-other", page).path("status").asInt()).isEqualTo(403);

        consents("beauty", consent(ALICE, "CLIENT", false, T2));
        erasedEverywhere(BORIS);
        var held = json();
        var list = held.putArray("choices");
        for (String[] row : new String[][] {{ALICE, "CLIENT", "true"}, {ALICE, "PRO", "false"},
            {BORIS, "CLIENT", "true"}}) {
            list.addObject().put("kind", "CONSENT").put("subject", row[0]).put("scope", row[1]).put("name", "push")
                    .put("allowed", Boolean.parseBoolean(row[2]));
        }
        JsonNode choiceDiff = reconcile("choices", "svc-home", held);
        assertThat(choiceDiff.path("violations").toString()).isEqualTo("[0]");
        assertThat(choiceDiff.path("unknown").toString()).isEqualTo("[1]");
        assertThat(choiceDiff.path("erased").toString()).isEqualTo("[2]");
    }
}
