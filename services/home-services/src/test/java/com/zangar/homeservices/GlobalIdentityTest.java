package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.globalsync.application.Backfill;
import com.zangar.homeservices.globalsync.application.ErasureWorker;
import com.zangar.homeservices.globalsync.application.StreamPulls;
import com.zangar.homeservices.marketing.application.ConsentService;
import com.zangar.homeservices.marketing.application.MarketingEventService;
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.domain.SegmentRule;
import com.zangar.homeservices.marketing.infrastructure.ConsentRepository;
import com.zangar.homeservices.marketing.infrastructure.PushRepository;
import com.zangar.homeservices.marketing.infrastructure.SegmentRepository;
import com.zangar.homeservices.trust.infrastructure.CentralAuditRelay;
import io.micrometer.core.instrument.MeterRegistry;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.request.RequestPostProcessor;
import tools.jackson.databind.JsonNode;

/** Identity, companies and cities through the global channel, with the parts switched on. Own database. */
@SpringBootTest
@AutoConfigureMockMvc
class GlobalIdentityTest extends IntegrationBase {
    private static final CentralAuditStub PLATFORM = new CentralAuditStub();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        props(r);
        String url = isolatedDatabase("global_identity");
        r.add("DB_URL", () -> url);
        r.add("spring.flyway.url", () -> url);
        r.add("zangar.fraud.evaluation-enabled", () -> "false");
        r.add("zangar.account-deletion.execute", () -> "true");
        r.add("zangar.account-deletion.sweep-initial-ms", () -> "3600000");
        r.add("zangar.account-deletion.grace-days", () -> "0");
        r.add("zangar.global.companies.enabled", () -> "true");
        r.add("zangar.global.cities.enabled", () -> "true");
        r.add("zangar.global.backfill-page", () -> "2");
        PLATFORM.identity(r);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired CentralAuditRelay relay;
    @Autowired StreamPulls streams;
    @Autowired ErasureWorker erasures;
    @Autowired Backfill backfill;
    @Autowired ConsentService consents;
    @Autowired ConsentRepository consentRows;
    @Autowired SegmentRepository segments;
    @Autowired PushRepository pushes;
    @Autowired MarketingEventService events;
    @Autowired ApplicationContext context;
    @MockitoBean IdentityAdminClient identities;

    @BeforeEach void clean() {
        send();
        PLATFORM.received.clear();
        PLATFORM.missing = false;
    }

    private void send() {
        while (relay.send() > 0) {
            // one batch at a time
        }
    }

    private static RequestPostProcessor client(String subject) {
        return SecurityMockMvcRequestPostProcessors.jwt()
                .jwt(j -> j.subject(subject).claim("azp", "zangar-client"))
                .authorities(new SimpleGrantedAuthority("ROLE_consumer"));
    }

    private String ok(MockHttpServletRequestBuilder request) throws Exception {
        return mvc.perform(request).andExpect(status().is2xxSuccessful()).andReturn().getResponse()
                .getContentAsString();
    }

    private JsonNode json(MockHttpServletRequestBuilder request) throws Exception {
        return CentralAuditStub.JSON.readTree(ok(request));
    }

    private long number(String sql, Object... params) {
        return jdbc.sql(sql).params(params).query(Long.class).single();
    }

    private static String person(String prefix) {
        return prefix + "-" + BookingApiTest.uid();
    }

    private List<JsonNode> of(String type, String subject) {
        return PLATFORM.allOfType(type).stream()
                .filter(e -> subject.equals(e.get("payload").path("subject").asString())).toList();
    }

    private void profile(String subject) throws Exception {
        ok(put("/api/v1/me/profile").with(client(subject)).contentType("application/json")
                .content("{\"displayName\":\"Test\"}"));
    }

    private void consent(String subject, boolean push) throws Exception {
        ok(put("/api/v1/me/marketing/consent").with(client(subject)).contentType("application/json")
                .content("{\"push\":" + push + "}"));
    }

    private void askDeletion(String subject) throws Exception {
        ok(post("/api/v1/me/account-deletion").with(client(subject)).contentType("application/json")
                .content("{\"confirm\":true}"));
    }

    @Test void changesAreQueuedAsTheRowsNowAre() throws Exception {
        String subject = person("capture");
        UUID address = UUID.randomUUID();
        UUID installation = UUID.randomUUID();
        profile(subject);
        ok(put("/api/v1/me/addresses/" + address).with(client(subject)).contentType("application/json")
                .content("{\"street\":\"Test street 1\"}"));
        ok(put("/api/v1/notifications/devices").with(client(subject)).contentType("application/json")
                .content("{\"app\":\"client\",\"installationId\":\"" + installation + "\",\"platform\":\"android\","
                        + "\"token\":\"test-token-" + installation + "\",\"locale\":\"ru\"}"));
        ok(put("/api/v1/notifications/preferences?app=client").with(client(subject)).contentType("application/json")
                .content("{\"ordersEnabled\":false}"));
        consent(subject, true);
        ok(put("/api/v1/me/marketing/consent").with(client(subject)).contentType("application/json")
                .content("{\"maxPerWeek\":2}"));
        ok(delete("/api/v1/me/addresses/" + address).with(client(subject)));
        ok(delete("/api/v1/notifications/devices?app=client&installationId=" + installation).with(client(subject)));
        send();

        assertThat(of("identity.profile.state", subject)).singleElement().satisfies(e -> {
            assertThat(e.get("aggregateId").asString()).isEqualTo(subject);
            assertThat(e.get("payload").get("displayName").asString()).isEqualTo("Test");
            assertThat(e.get("payload").get("changedAt").asString()).isNotBlank();
        });
        assertThat(PLATFORM.allOfType("identity.address.state")).extracting(e -> e.get("deleted").asBoolean())
                .containsExactly(false, true);
        assertThat(PLATFORM.allOfType("identity.device.state")).extracting(e -> e.get("aggregateId").asString())
                .containsOnly("client:" + installation).hasSize(2);
        assertThat(of("identity.preference.recorded", subject)).singleElement().satisfies(e -> {
            assertThat(e.get("payload").get("setting").asString()).isEqualTo("orders");
            assertThat(e.get("payload").get("allowed").asBoolean()).isFalse();
            assertThat(e.get("payload").get("actAt").asString()).isNotBlank();
        });
        assertThat(of("identity.consent.recorded", subject)).singleElement()
                .satisfies(e -> assertThat(e.get("payload").get("channel").asString()).isEqualTo("push"));
        assertThat(of("identity.delivery_pref.state", subject)).singleElement()
                .satisfies(e -> assertThat(e.get("payload").get("maxPerWeek").asInt()).isEqualTo(2));
    }

    @Test void aFailingQueueNeverLosesTheChange() throws Exception {
        String subject = person("kept");
        jdbc.sql("ALTER TABLE global_outbox RENAME TO global_outbox_away").update();
        try {
            profile(subject);
            consent(subject, true);
        } finally {
            jdbc.sql("ALTER TABLE global_outbox_away RENAME TO global_outbox").update();
        }
        assertThat(number("SELECT count(*) FROM user_profile WHERE subject = ?", subject)).isOne();
        assertThat(number("SELECT count(*) FROM mkt_consent WHERE subject = ? AND granted", subject)).isOne();
    }

    @Test void aWithdrawalFromThePlatformAppliesUntilThePersonAllowsAgain() throws Exception {
        String subject = person("withdrawn");
        consent(subject, true);
        assertThat(consents.granted(subject, "push")).isTrue();
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"CLIENT\":{\"push\":false,"
                + "\"delivery\":{\"maxPerWeek\":1}}},\"notifications\":{\"client\":{\"push\":false,\"details\":false}}}");
        streams.pull();

        assertThat(consents.granted(subject, "push")).isFalse();
        JsonNode view = json(get("/api/v1/me/marketing/consent").with(client(subject)));
        assertThat(view.get("push").asBoolean()).isFalse();
        assertThat(view.get("maxPerWeek").asInt()).isEqualTo(1);
        JsonNode settings = json(get("/api/v1/notifications/preferences?app=client").with(client(subject)));
        assertThat(settings.get("pushEnabled").asBoolean()).isFalse();
        assertThat(settings.get("hideDetails").asBoolean()).isTrue();
        // What the person stored here is untouched.
        assertThat(number("SELECT count(*) FROM mkt_consent WHERE subject = ? AND granted", subject)).isOne();

        send();
        PLATFORM.received.clear();
        consent(subject, true);
        settings = json(put("/api/v1/notifications/preferences?app=client").with(client(subject))
                .contentType("application/json").content("{\"pushEnabled\":true}"));
        send();
        assertThat(settings.get("pushEnabled").asBoolean()).isTrue();
        assertThat(consents.granted(subject, "push")).isTrue();
        assertThat(of("identity.consent.recorded", subject)).singleElement()
                .satisfies(e -> assertThat(e.get("payload").get("allowed").asBoolean()).isTrue());
        assertThat(of("identity.preference.recorded", subject)).hasSize(1);
    }

    @Test void quietHoursSetElsewhereApplyBesideThoseSetHere() throws Exception {
        String subject = person("quiet");
        ok(put("/api/v1/me/marketing/consent").with(client(subject)).contentType("application/json")
                .content("{\"push\":true,\"quietStartMinute\":60,\"quietEndMinute\":120}"));
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"CLIENT\":{\"delivery\":"
                + "{\"quietStartMinute\":100,\"quietEndMinute\":200,\"maxPerWeek\":3}}}}");
        streams.pull();

        assertThat(consents.quietMinutesLeft(Audience.CLIENT, subject, 60)).isEqualTo(140);
        assertThat(consents.quietMinutesLeft(Audience.CLIENT, subject, 199)).isOne();
        assertThat(consents.quietMinutesLeft(Audience.CLIENT, subject, 200)).isZero();
        // What the person stored and sees here is untouched.
        assertThat(json(get("/api/v1/me/marketing/consent").with(client(subject))).get("quietEndMinute").asInt())
                .isEqualTo(120);

        // Another limit chosen here says nothing about quiet hours.
        ok(put("/api/v1/me/marketing/consent").with(client(subject)).contentType("application/json")
                .content("{\"maxPerWeek\":2}"));
        assertThat(consents.quietMinutesLeft(Audience.CLIENT, subject, 150)).isEqualTo(50);
        // A window chosen here is newer than the published one.
        ok(put("/api/v1/me/marketing/consent").with(client(subject)).contentType("application/json")
                .content("{\"quietStartMinute\":0,\"quietEndMinute\":0}"));
        assertThat(consents.quietMinutesLeft(Audience.CLIENT, subject, 150)).isZero();

        // The platform publishing no window removes what was copied.
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"CLIENT\":{\"delivery\":"
                + "{\"quietStartMinute\":100,\"quietEndMinute\":200,\"maxPerWeek\":7}}}}");
        streams.pull();
        assertThat(number("SELECT count(*) FROM global_restriction WHERE subject = ? AND kind = 'quiet'", subject))
                .isEqualTo(2);
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"CLIENT\":{\"delivery\":"
                + "{\"quietStartMinute\":0,\"quietEndMinute\":0,\"maxPerWeek\":7}}}}");
        streams.pull();
        assertThat(number("SELECT count(*) FROM global_restriction WHERE subject = ?", subject)).isZero();
        // One database, one projection: its lag gauge needs no shard.
        assertThat(context.getBean(MeterRegistry.class).get("zangar.global.projection.lag")
                .tag("stream", "identity-home").gauges()).singleElement()
                .satisfies(g -> assertThat(g.getId().getTag("shard")).isNull());
    }

    @Test void whatAResynchronisationNoLongerFindsIsNotTreatedAsErased() throws Exception {
        String subject = person("orphan");
        profile(subject);
        consent(subject, true);
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"CLIENT\":{\"push\":false}}}");
        PLATFORM.publish("identity-home", "erasure", subject, "{\"subject\":\"" + subject + "\",\"state\":\"PENDING\"}");
        streams.pull();
        assertThat(number("SELECT count(*) FROM global_erasure WHERE subject = ?", subject)).isOne();

        // The platform no longer has either, without a tombstone, as after a restore of an older backup.
        PLATFORM.streams.get("identity-home").removeIf(e -> subject.equals(e.get("aggregateId").asString()));
        jdbc.sql("UPDATE global_cursor SET position = 0, generation = generation + 1, recovering = true "
                + "WHERE stream = 'identity-home'").update();
        streams.pull();
        erasures.run();

        assertThat(consents.granted(subject, "push")).isFalse();
        assertThat(number("SELECT count(*) FROM global_erasure WHERE subject = ?", subject)).isZero();
        assertThat(number("SELECT count(*) FROM user_profile WHERE subject = ?", subject)).isOne();
        verify(identities, never()).disableUser(subject);
    }

    @Test void marketingIsHeldWhileADeletionIsPending() throws Exception {
        String subject = person("held");
        consent(subject, true);
        askDeletion(subject);
        assertThat(consents.granted(subject, "push")).isFalse();
        // The person's own view of the consent does not change.
        assertThat(json(get("/api/v1/me/marketing/consent").with(client(subject))).get("push").asBoolean()).isTrue();
        ok(delete("/api/v1/me/account-deletion").with(client(subject)));
        assertThat(consents.granted(subject, "push")).isTrue();
    }

    @Test void aDeletionAskedHereLeavesTheSignInToThePlatform() throws Exception {
        String subject = person("home-deletion");
        profile(subject);
        consent(subject, true);
        askDeletion(subject);
        ReflectionTestUtils.invokeMethod(context.getBean("accountDeletionSweeper"), "sweep");

        verify(identities, never()).disableUser(subject);
        assertThat(number("SELECT count(*) FROM user_profile WHERE subject = ?", subject)).isZero();
        assertThat(number("SELECT count(*) FROM global_outbox WHERE payload->>'subject' = ? "
                + "AND event_type <> 'identity.account.erased' AND event_type NOT LIKE 'trust.%'", subject)).isZero();
        send();
        assertThat(of("identity.account.erased", subject)).singleElement()
                .satisfies(e -> assertThat(e.get("aggregateId").asString()).isEqualTo(subject));

        // Another domain has not answered yet: nothing more happens, and no answer overrides "erased".
        PLATFORM.publish("identity-home", "erasure", subject, "{\"subject\":\"" + subject + "\",\"state\":\"PENDING\"}");
        streams.pull();
        erasures.run();
        send();
        assertThat(of("identity.erasure.cleared", subject)).isEmpty();

        PLATFORM.publish("identity-home", "account", subject, null);
        streams.pull();
        erasures.run();
        send();
        verify(identities).disableUser(subject);
        assertThat(of("identity.erasure.acknowledged", subject)).hasSize(1);
        assertThat(number("SELECT count(*) FROM global_erasure WHERE subject = ?", subject)).isZero();
    }

    @Test void erasuresAreSentAgainWhenMarkedAfterAPlatformRestore() throws Exception {
        String subject = person("replayed");
        profile(subject);
        askDeletion(subject);
        ReflectionTestUtils.invokeMethod(context.getBean("accountDeletionSweeper"), "sweep");
        // Purged here and still waiting for the platform: already in the log, so a restore cannot lose it.
        assertThat(number("SELECT count(*) FROM global_erasure_log WHERE subject = ? AND NOT replay", subject)).isOne();
        PLATFORM.publish("identity-home", "account", subject, null);
        streams.pull();
        erasures.run();
        send();
        assertThat(number("SELECT count(*) FROM global_erasure WHERE subject = ?", subject)).isZero();
        assertThat(number("SELECT count(*) FROM global_erasure_log WHERE subject = ?", subject)).isOne();
        PLATFORM.received.clear();
        erasures.run();
        send();
        assertThat(of("identity.account.erased", subject)).as("nothing is replayed unasked").isEmpty();

        for (int round = 1; round <= 2; round++) {
            PLATFORM.received.clear();
            jdbc.sql("UPDATE global_erasure_log SET replay = true WHERE subject = ?").param(subject).update();
            erasures.run();
            erasures.run();
            send();
            assertThat(of("identity.account.erased", subject)).singleElement()
                    .satisfies(e -> assertThat(e.get("aggregateId").asString()).isEqualTo(subject));
        }
        assertThat(number("SELECT count(*) FROM global_erasure_log WHERE replay")).isZero();
    }

    @Test void aPlatformDeletionWaitsForAStaffRoleAndThenErases() throws Exception {
        String subject = person("platform-deletion");
        profile(subject);
        jdbc.sql("INSERT INTO control_operator(subject, display_name, role, invited_by) "
                + "VALUES (?, 'Op', 'support', 'test')").param(subject).update();
        PLATFORM.publish("identity-home", "erasure", subject, "{\"subject\":\"" + subject + "\",\"state\":\"PENDING\"}");
        streams.pull();
        erasures.run();
        erasures.run();
        send();
        assertThat(of("identity.erasure.blocked", subject)).singleElement()
                .satisfies(e -> assertThat(e.get("payload").get("reason").asString()).isEqualTo("staff_role"));

        // Even a decided erasure does not take the sign-in of someone who works here.
        PLATFORM.publish("identity-home", "account", subject, null);
        streams.pull();
        erasures.run();
        verify(identities, never()).disableUser(subject);
        assertThat(number("SELECT count(*) FROM user_profile WHERE subject = ?", subject)).isOne();

        jdbc.sql("DELETE FROM control_operator WHERE subject = ?").param(subject).update();
        erasures.run();
        send();
        verify(identities).disableUser(subject);
        assertThat(number("SELECT count(*) FROM user_profile WHERE subject = ?", subject)).isZero();
        assertThat(of("identity.erasure.acknowledged", subject)).hasSize(1);
    }

    @Test void aPendingDeletionWithoutObstaclesIsCleared() throws Exception {
        String subject = person("cleared");
        PLATFORM.publish("identity-home", "erasure", subject, "{\"subject\":\"" + subject + "\",\"state\":\"PENDING\"}");
        streams.pull();
        erasures.run();
        erasures.run();
        send();
        assertThat(of("identity.erasure.cleared", subject)).hasSize(1);
        verify(identities, never()).disableUser(subject);
    }

    @Test void theBackfillSendsExistingRowsResumesAndIsRepairedByReconciliation() {
        String subject = person("existing");
        List<String> others = List.of(person("existing"), person("existing"), person("existing"));
        for (String s : java.util.stream.Stream.concat(java.util.stream.Stream.of(subject), others.stream()).toList()) {
            jdbc.sql("INSERT INTO user_profile(subject, display_name) VALUES (?, 'Old')").param(s).update();
        }
        jdbc.sql("INSERT INTO mkt_consent(subject, channel, granted) VALUES (?, 'sms', false)").param(subject).update();
        jdbc.sql("INSERT INTO partner(id, name, city) VALUES (?, 'Test company', 'almaty')")
                .param(UUID.randomUUID()).update();
        jdbc.sql("DELETE FROM global_backfill").update();
        jdbc.sql("DELETE FROM global_reconciliation").update();

        backfill.run();
        send();
        assertThat(of("identity.profile.state", subject)).hasSize(1);
        assertThat(of("identity.consent.recorded", subject)).singleElement()
                .satisfies(e -> assertThat(e.get("payload").get("actAt").asString()).isNotBlank());
        assertThat(PLATFORM.allOfType("companies.profile.changed")).isNotEmpty();
        assertThat(number("SELECT count(*) FROM global_backfill WHERE NOT done")).isZero();
        long profiles = number("SELECT sent FROM global_backfill WHERE kind = 'PROFILE'");
        assertThat(profiles).isEqualTo(number("SELECT count(*) FROM user_profile"));
        assertThat(number("SELECT local_count FROM global_reconciliation WHERE kind = 'PROFILE'")).isEqualTo(profiles);

        PLATFORM.received.clear();
        backfill.run();
        send();
        // Finished and recently compared: nothing is sent again.
        assertThat(of("identity.profile.state", subject)).isEmpty();

        PLATFORM.missing = true;
        jdbc.sql("DELETE FROM global_reconciliation").update();
        backfill.run();
        send();
        assertThat(of("identity.profile.state", subject)).hasSize(1);
        assertThat(of("identity.consent.recorded", subject)).hasSize(1);
        assertThat(number("SELECT missing FROM global_reconciliation WHERE kind = 'PROFILE'")).isEqualTo(profiles);
    }

    private static RequestPostProcessor staff(String subject, String app, String role) {
        return SecurityMockMvcRequestPostProcessors.jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-" + app))
                .authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    private RequestPostProcessor as(Audience audience, String subject) {
        return switch (audience) {
            case CLIENT -> client(subject);
            case PRO -> staff(subject, "pro", "pro");
            case BUSINESS -> staff(subject, "business", "business");
        };
    }

    private static String path(Audience audience) {
        return switch (audience) {
            case CLIENT -> "/api/v1/me/marketing/consent";
            case PRO -> "/api/v1/pro/marketing/consent";
            case BUSINESS -> "/api/v1/partner/marketing/consent";
        };
    }

    private void choose(Audience audience, String subject, String body) throws Exception {
        ok(put(path(audience)).with(as(audience, subject)).contentType("application/json").content(body));
    }

    private JsonNode shown(Audience audience, String subject) throws Exception {
        return json(get(path(audience)).with(as(audience, subject)));
    }

    private boolean sendable(Audience audience, String subject) {
        return consentRows.sendable(audience, subject, "push");
    }

    /** Who a marketing push of the audience would go to, out of these people. */
    private List<String> reached(Audience audience, List<String> people) {
        return segments.pushAudience(audience, new SegmentRule.Compiled("true", Map.of()), 1000, UUID.randomUUID())
                .stream().filter(people::contains).toList();
    }

    private void member(Audience audience, String subject) {
        jdbc.sql("INSERT INTO mkt_audience_member(subject, audience, direction) VALUES (?, ?, 'beauty')")
                .params(subject, audience.name()).update();
    }

    @Test void consentAndPreferencesAreReportedPerAudience() throws Exception {
        String subject = person("audiences");
        choose(Audience.PRO, subject, "{\"push\":true,\"maxPerWeek\":2}");
        choose(Audience.BUSINESS, subject, "{\"push\":true,\"maxPerWeek\":5}");
        send();

        assertThat(of("identity.consent.recorded", subject)).extracting(e -> e.get("payload").get("audience")
                .asString()).containsExactlyInAnyOrder("PRO", "BUSINESS");
        assertThat(of("identity.delivery_pref.state", subject)).extracting(e -> e.get("aggregateId").asString() + " "
                + e.get("payload").get("audience").asString() + " " + e.get("payload").get("maxPerWeek").asInt())
                .containsExactlyInAnyOrder(subject + ":PRO PRO 2", subject + ":BUSINESS BUSINESS 5");
    }

    @Test void aRestrictionOfOneAudienceNeverAppliesToAnother() throws Exception {
        String subject = person("one-audience");
        for (Audience audience : Audience.values()) {
            choose(audience, subject, "{\"push\":true}");
        }
        member(Audience.PRO, subject);
        member(Audience.BUSINESS, subject);
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"PRO\":{\"push\":false},"
                + "\"BUSINESS\":{\"delivery\":{\"maxPerWeek\":1,\"quietStartMinute\":700,\"quietEndMinute\":800}}}}");
        streams.pull();

        assertThat(sendable(Audience.CLIENT, subject)).isTrue();
        assertThat(sendable(Audience.PRO, subject)).isFalse();
        assertThat(sendable(Audience.BUSINESS, subject)).isTrue();
        assertThat(shown(Audience.CLIENT, subject).get("push").asBoolean()).isTrue();
        assertThat(shown(Audience.PRO, subject).get("push").asBoolean()).isFalse();
        assertThat(shown(Audience.BUSINESS, subject).get("maxPerWeek").asInt()).isEqualTo(1);
        assertThat(shown(Audience.CLIENT, subject).get("maxPerWeek").asInt()).isNotEqualTo(1);
        assertThat(consents.quietMinutesLeft(Audience.BUSINESS, subject, 750)).isEqualTo(50);
        assertThat(consents.quietMinutesLeft(Audience.CLIENT, subject, 750)).isZero();
        assertThat(consents.quietMinutesLeft(Audience.PRO, subject, 750)).isZero();
        assertThat(reached(Audience.PRO, List.of(subject))).isEmpty();
        assertThat(reached(Audience.BUSINESS, List.of(subject))).containsExactly(subject);

        // Allowing again as a specialist lifts that restriction and no other.
        choose(Audience.PRO, subject, "{\"push\":true}");
        assertThat(sendable(Audience.PRO, subject)).isTrue();
        assertThat(reached(Audience.PRO, List.of(subject))).containsExactly(subject);
        assertThat(number("SELECT count(*) FROM global_restriction WHERE subject = ? AND scope = 'BUSINESS'", subject))
                .isEqualTo(3);
        choose(Audience.BUSINESS, subject, "{\"maxPerWeek\":4,\"quietStartMinute\":0,\"quietEndMinute\":0}");
        assertThat(number("SELECT count(*) FROM global_restriction WHERE subject = ?", subject)).isZero();
    }

    @Test void pushSwitchedOffOnThePlatformStopsThatAppsMarketing() throws Exception {
        String subject = person("app-off");
        choose(Audience.PRO, subject, "{\"push\":true}");
        choose(Audience.BUSINESS, subject, "{\"push\":true}");
        member(Audience.PRO, subject);
        member(Audience.BUSINESS, subject);
        PLATFORM.publish("identity-home", "account", subject, "{\"notifications\":{\"pro\":{\"push\":false}}}");
        streams.pull();

        assertThat(pushes.pushEnabled(Audience.PRO, subject)).isFalse();
        assertThat(pushes.pushEnabled(Audience.BUSINESS, subject)).isTrue();
        assertThat(reached(Audience.PRO, List.of(subject))).isEmpty();
        assertThat(reached(Audience.BUSINESS, List.of(subject))).containsExactly(subject);
    }

    @Test void aPendingDeletionHoldsEveryAudience() throws Exception {
        String subject = person("held-audiences");
        choose(Audience.PRO, subject, "{\"push\":true}");
        choose(Audience.BUSINESS, subject, "{\"push\":true}");
        member(Audience.PRO, subject);
        PLATFORM.publish("identity-home", "erasure", subject, "{\"subject\":\"" + subject + "\",\"state\":\"PENDING\"}");
        streams.pull();

        assertThat(sendable(Audience.PRO, subject)).isFalse();
        assertThat(sendable(Audience.BUSINESS, subject)).isFalse();
        assertThat(reached(Audience.PRO, List.of(subject))).isEmpty();
        // The person's own view does not change.
        assertThat(shown(Audience.PRO, subject).get("push").asBoolean()).isTrue();
    }

    @Test void theBackfillSendsEveryAudienceWithTheTimeOfItsOwnAct() {
        String subject = person("existing-audiences");
        jdbc.sql("INSERT INTO mkt_consent(subject, channel, granted) VALUES (?, 'push', true)").param(subject).update();
        jdbc.sql("INSERT INTO mkt_audience_consent(subject, audience, channel, granted) VALUES (?, 'PRO', 'push', true), "
                + "(?, 'BUSINESS', 'push', false)").params(subject, subject).update();
        jdbc.sql("INSERT INTO mkt_audience_delivery_pref(subject, audience, quiet_start_minute, quiet_end_minute, "
                + "max_per_week) VALUES (?, 'PRO', 0, 0, 3)").param(subject).update();
        // A specialist's act, newer than anything this person did as a customer (who has no history at all).
        jdbc.sql("INSERT INTO mkt_consent_event(subject_hash, audience, channel, granted, source) "
                + "VALUES (?, 'PRO', 'push', true, 'app_settings')").param(events.hash(subject)).update();
        jdbc.sql("DELETE FROM global_backfill").update();
        jdbc.sql("DELETE FROM global_reconciliation").update();

        backfill.run();
        send();
        Map<String, JsonNode> sent = of("identity.consent.recorded", subject).stream().map(e -> e.get("payload"))
                .collect(Collectors.toMap(p -> p.get("audience").asString(), p -> p));
        assertThat(sent).containsOnlyKeys("CLIENT", "PRO", "BUSINESS");
        assertThat(sent.get("CLIENT").has("actAt")).as("no act of this audience is known").isFalse();
        assertThat(sent.get("PRO").has("actAt")).isTrue();
        assertThat(sent.get("BUSINESS").has("actAt")).as("a refusal carries the time of the row").isTrue();
        assertThat(of("identity.delivery_pref.state", subject)).singleElement()
                .satisfies(e -> assertThat(e.get("aggregateId").asString()).isEqualTo(subject + ":PRO"));

        PLATFORM.missing = true;
        PLATFORM.received.clear();
        jdbc.sql("DELETE FROM global_reconciliation").update();
        backfill.run();
        send();
        assertThat(of("identity.consent.recorded", subject)).hasSize(3);
        assertThat(of("identity.delivery_pref.state", subject)).hasSize(1);
    }

    @Test void anErasedAccountLeavesNoMarketingRowsOfAnyAudience() throws Exception {
        String subject = person("erased-audiences");
        choose(Audience.PRO, subject, "{\"push\":true,\"maxPerWeek\":2}");
        choose(Audience.BUSINESS, subject, "{\"push\":true}");
        member(Audience.PRO, subject);
        PLATFORM.publish("identity-home", "account", subject, "{\"marketing\":{\"PRO\":{\"push\":false}}}");
        streams.pull();
        PLATFORM.publish("identity-home", "account", subject, null);
        streams.pull();
        erasures.run();
        send();

        for (String table : List.of("mkt_audience_consent", "mkt_audience_delivery_pref", "mkt_audience_member",
                "global_restriction")) {
            assertThat(number("SELECT count(*) FROM " + table + " WHERE subject = ?", subject)).as(table).isZero();
        }
        assertThat(number("SELECT count(*) FROM global_outbox WHERE payload->>'subject' = ? AND delivered_at IS NULL",
                subject)).isZero();
    }

    @Test void citiesAndCompaniesAreProjected() {
        UUID company = UUID.randomUUID();
        UUID city = UUID.randomUUID();
        PLATFORM.publish("companies", "company", company.toString(), "{\"status\":\"ACTIVE\",\"name\":\"C\","
                + "\"profiles\":[{\"domain\":\"home\",\"profileId\":\"" + UUID.randomUUID() + "\"}]}");
        PLATFORM.publish("cities", "city", city.toString(), "{\"slug\":\"testcity\",\"nameRu\":\"a\",\"nameKk\":\"b\","
                + "\"nameEn\":\"c\",\"timeZone\":\"Asia/Almaty\",\"active\":true}");
        streams.pull();
        assertThat(number("SELECT count(*) FROM global_company WHERE id = ?", company)).isOne();
        assertThat(number("SELECT count(*) FROM global_city WHERE id = ?", city)).isOne();
    }
}
