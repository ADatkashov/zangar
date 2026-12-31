package com.zangar.beauty;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

import com.zangar.beauty.global.application.GlobalBackfill;
import com.zangar.beauty.global.application.GlobalErasure;
import com.zangar.beauty.global.application.GlobalReconciliation;
import com.zangar.beauty.global.application.GlobalRelay;
import com.zangar.beauty.global.application.GlobalSync;
import com.zangar.beauty.notifications.domain.PushProvider;
import com.zangar.beauty.notifications.infrastructure.PushWorker;
import com.zangar.beauty.shared.PushRestrictions;
import com.zangar.dbrouting.registry.CityIds;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.config.AutowireCapableBeanFactory;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.annotation.Import;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.testcontainers.containers.PostgreSQLContainer;
import tools.jackson.databind.JsonNode;

/** The global data channel switched on (ADR-025): one database, a stub platform, the jobs driven by the test. */
@SpringBootTest(properties = {"zangar.global.backfill-generation=1", "zangar.global.backfill-page=2"})
@AutoConfigureMockMvc
@DirtiesContext
@Import(TestFeatureFlags.class)
class GlobalChannelApiTest {
    private static final PostgreSQLContainer<?> DATABASE = new PostgreSQLContainer<>("postgres:17");
    private static final PlatformStub PLATFORM = new PlatformStub();

    static {
        DATABASE.start();
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        r.add("zangar.control.bootstrap-super-admins", () -> "ctl-1");
        r.add("DB_URL", DATABASE::getJdbcUrl);
        r.add("DB_USER", DATABASE::getUsername);
        r.add("DB_PASSWORD", DATABASE::getPassword);
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
        r.add("spring.flyway.enabled", () -> "true");
        r.add("spring.flyway.url", DATABASE::getJdbcUrl);
        r.add("spring.flyway.user", DATABASE::getUsername);
        r.add("spring.flyway.password", DATABASE::getPassword);
        PLATFORM.configure(r);
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient jdbc;
    @Autowired GlobalRelay relay;
    @Autowired GlobalSync sync;
    @Autowired GlobalErasure erasure;
    @Autowired GlobalBackfill backfill;
    @Autowired GlobalReconciliation reconciliation;
    @Autowired PushRestrictions restrictions;
    @Autowired AutowireCapableBeanFactory beans;

    @Test
    void changesAreReportedWithTheBusinessTransaction() throws Exception {
        String operator = subject("op");
        perform(post("/api/v1/control/admins").with(control()).contentType("application/json")
                .content("{\"subject\":\"" + operator + "\",\"displayName\":\"Op\",\"role\":\"support\"}"), 201);
        perform(post("/api/v1/control/admins/" + operator + "/deactivate").with(control()), 200);
        String owner = subject("biz");
        String salon = salon("almaty", owner, 201);
        String consumer = subject("consumer");
        UUID installation = UUID.randomUUID();
        device(consumer, installation, token());
        perform(put("/api/v1/notifications/preferences?app=client").with(as(consumer, "consumer", "client"))
                .contentType("application/json").content("{\"pushEnabled\":false}"), 200);
        String second = subject("consumer");
        UUID other = UUID.randomUUID();
        device(second, other, token());
        perform(delete("/api/v1/notifications/devices?app=client&installationId=" + other)
                .with(as(second, "consumer", "client")), 204);
        relay.send();

        JsonNode state = PLATFORM.last("identity.operator.state", operator).get("payload");
        assertThat(state.get("role").asString()).isEqualTo("support");
        assertThat(state.get("active").asBoolean()).isFalse();
        JsonNode profile = PLATFORM.last("companies.profile.changed", salon);
        assertThat(profile.get("cityId").asString()).isEqualTo(CityIds.of("almaty").toString());
        assertThat(profile.get("payload").get("members").get(0).asString()).isEqualTo(owner);
        assertThat(PLATFORM.last("identity.device.state", "client:" + installation).get("deleted").asBoolean())
                .isFalse();
        assertThat(PLATFORM.last("identity.device.state", "client:" + other).get("deleted").asBoolean()).isTrue();
        assertThat(PLATFORM.last("identity.preference.recorded", consumer + ":client:push").get("payload")
                .get("allowed").asBoolean()).isFalse();
        assertThat(PLATFORM.ofType("trust.security_event.recorded")).extracting(e -> e.get("payload").get("action")
                .asString()).contains("operator.invited", "operator.deactivated", "partner.created");
        assertThat(PLATFORM.ofType("trust.security_event.recorded")).allSatisfy(e -> {
            assertThat(e.get("payload").get("correlationId").asString()).isNotBlank();
            assertThat(e.get("payload").get("actorRole").asString()).isEqualTo("control");
        });
        assertThat(count("global_outbox WHERE delivered_at IS NULL")).isZero();
    }

    @Test
    void theCityRegistryDecidesWhereASalonMayOpen() throws Exception {
        // Before the registry has been received nothing changes.
        salon("nowhere-yet", subject("biz"), 201);
        city("almaty", "Asia/Almaty", true);
        city("aktau", "Asia/Aqtau", true);
        city("closed-town", "Asia/Almaty", false);
        sync.pull();

        String aktau = salon("aktau", subject("biz"), 201);
        assertThat(jdbc.sql("SELECT timezone FROM partner WHERE id = ?::uuid").param(aktau).query(String.class)
                .single()).isEqualTo("Asia/Aqtau");
        assertThat(salon("nowhere", subject("biz"), 400)).isEqualTo("unknown_city");
        assertThat(salon("closed-town", subject("biz"), 400)).isEqualTo("unknown_city");
    }

    @Test
    void restrictionsFromTheGlobalIdentityAreAppliedAndLifted() throws Exception {
        String consumer = subject("consumer");
        UUID installation = UUID.randomUUID();
        device(consumer, installation, token());
        UUID row = jdbc.sql("SELECT id FROM notification_device WHERE installation_id = ?").param(installation)
                .query(UUID.class).single();
        assertThat(restrictions.blocks(consumer, "client", row)).isFalse();

        PLATFORM.publish("identity-beauty", "account", consumer, "{\"notifications\":{\"client\":{\"push\":false}}}");
        sync.pull();
        assertThat(restrictions.blocks(consumer, "client", row)).isTrue();
        PLATFORM.publish("identity-beauty", "account", consumer, "{\"notifications\":{\"client\":{\"push\":true}}}");
        sync.pull();
        assertThat(restrictions.blocks(consumer, "client", row)).isFalse();

        // Another account now holds this installation.
        PLATFORM.publish("identity-beauty", "device", "client:" + installation, "{\"subject\":\"someone-else\","
                + "\"app\":\"client\",\"installationId\":\"" + installation + "\"}");
        sync.pull();
        assertThat(restrictions.blocks(consumer, "client", row)).isTrue();
        device(consumer, installation, token());
        assertThat(restrictions.blocks(consumer, "client", row)).isFalse();
    }

    @Test
    void whatAResynchronisationNoLongerFindsIsNotTreatedAsErased() throws Exception {
        String consumer = subject("consumer");
        String asked = subject("consumer");
        PLATFORM.publish("identity-beauty", "account", consumer, "{\"notifications\":{\"client\":{\"push\":false}}}");
        PLATFORM.publish("identity-beauty", "erasure", asked, "{\"subject\":\"" + asked + "\",\"state\":\"PENDING\"}");
        sync.pull();
        PLATFORM.lose("identity-beauty", consumer);
        PLATFORM.lose("identity-beauty", asked);
        sync.resync("identity-beauty");
        sync.pull();
        // The restriction stays, the request that no longer exists is dropped, and nobody is erased.
        assertThat(count("global_push_restriction WHERE subject = '" + consumer + "'")).isOne();
        assertThat(count("global_erasure WHERE subject IN ('" + consumer + "', '" + asked + "')")).isZero();
    }

    @Test
    void theSenderHonoursARestrictionAndReportsADeviceTheProviderRefuses() throws Exception {
        String consumer = subject("consumer");
        UUID installation = UUID.randomUUID();
        device(consumer, installation, token());
        booking(consumer, salon("almaty", subject("biz"), 201), "confirmed");
        jdbc.sql("UPDATE appointment_request SET slot_start = now() + interval '30 minutes', "
                + "slot_end = now() + interval '1 hour' WHERE consumer_subject = ?").param(consumer).update();
        PLATFORM.publish("identity-beauty", "account", consumer, "{\"notifications\":{\"client\":{\"push\":false}}}");
        sync.pull();

        List<String> sent = new ArrayList<>();
        var answer = new PushProvider.Result[] {PushProvider.Result.SENT};
        PushWorker worker = new PushWorker(jdbc, (to, locale, data) -> {
            sent.add(to);
            return answer[0];
        }, new SimpleMeterRegistry());
        beans.autowireBean(worker);
        drain(worker);
        assertThat(sent).isEmpty();

        PLATFORM.publish("identity-beauty", "account", consumer, "{}");
        sync.pull();
        jdbc.sql("UPDATE notification_outbox SET status = 'queued', attempts = 0, due_at = now() WHERE subject = ?")
                .param(consumer).update();
        answer[0] = PushProvider.Result.INVALID;
        drain(worker);
        relay.send();
        assertThat(sent).hasSize(1);
        assertThat(count("notification_device WHERE subject = '" + consumer + "'")).isZero();
        assertThat(PLATFORM.last("identity.device.state", "client:" + installation).get("deleted").asBoolean())
                .isTrue();
    }

    @Test
    void anAccountDeletionIsAnsweredPurgedAndConfirmed() throws Exception {
        String member = subject("biz");
        String salon = salon("almaty", member, 201);
        String consumer = subject("consumer");
        UUID installation = UUID.randomUUID();
        device(consumer, installation, token());
        booking(consumer, salon, "pending");
        UUID promo = UUID.randomUUID();
        jdbc.sql("INSERT INTO beauty_promo_code (id, partner_id, code, kind, value, starts_at, ends_at, created_by) "
                + "VALUES (?, ?::uuid, 'WELCOME', 'fixed', 100, now(), now() + interval '1 day', ?)")
                .params(promo, salon, member).update();
        jdbc.sql("INSERT INTO beauty_promo_redemption (id, promo_id, appointment_id, consumer_subject, status, "
                + "order_amount_tenge, discount_tenge, platform_funded_tenge, business_funded_tenge) "
                + "SELECT gen_random_uuid(), ?, id, consumer_subject, 'reserved', 1000, 100, 0, 100 "
                + "FROM appointment_request WHERE consumer_subject = ?").params(promo, consumer).update();
        jdbc.sql("INSERT INTO beauty_promo_failure (subject, reason, created_at) VALUES (?, 'unknown', now()), "
                + "('someone-else', 'unknown', now())").param(consumer).update();

        PLATFORM.publish("identity-beauty", "erasure", member, "{\"subject\":\"" + member + "\",\"state\":\"PENDING\"}");
        PLATFORM.publish("identity-beauty", "erasure", consumer,
                "{\"subject\":\"" + consumer + "\",\"state\":\"PENDING\"}");
        sync.pull();
        erasure.work();
        erasure.work();
        relay.send();
        assertThat(PLATFORM.last("identity.erasure.blocked", member).get("payload").get("reason").asString())
                .isEqualTo("business_member");
        assertThat(PLATFORM.last("identity.erasure.blocked", consumer).get("payload").get("reason").asString())
                .isEqualTo("active_booking");
        assertThat(PLATFORM.ofType("identity.erasure.blocked")).filteredOn(e -> e.get("aggregateId").asString()
                .equals(consumer)).as("an unchanged answer is not repeated").hasSize(1);

        jdbc.sql("UPDATE appointment_request SET status = 'cancelled' WHERE consumer_subject = ?").param(consumer)
                .update();
        erasure.work();
        relay.send();
        assertThat(PLATFORM.last("identity.erasure.cleared", consumer)).isNotNull();

        // A registration still queued when the account is erased must not leave afterwards.
        device(consumer, UUID.randomUUID(), token());
        PLATFORM.publish("identity-beauty", "account", consumer, null);
        sync.pull();
        erasure.work();
        assertThat(count("global_outbox WHERE delivered_at IS NULL AND aggregate_type = 'device'")).isZero();
        relay.send();

        assertThat(PLATFORM.last("identity.erasure.acknowledged", consumer)).isNotNull();
        assertThat(PLATFORM.ofType("trust.subject.erased")).extracting(e -> e.get("payload").get("subject").asString())
                .contains(consumer);
        assertThat(count("notification_device WHERE subject = '" + consumer + "'")).isZero();
        assertThat(count("appointment_request WHERE consumer_subject = '" + consumer + "'")).isOne();
        assertThat(count("appointment_request WHERE consumer_subject = '" + consumer
                + "' AND client_name IS NOT NULL")).isZero();
        assertThat(count("global_erasure WHERE subject = '" + consumer + "'")).isZero();
        assertThat(count("beauty_promo_failure WHERE subject = '" + consumer + "'")).isZero();
        assertThat(count("beauty_promo_failure WHERE subject = 'someone-else'")).isOne();
        // Kept under the pseudonymous id like payments; its retention period is not decided.
        assertThat(count("beauty_promo_redemption WHERE consumer_subject = '" + consumer + "'")).isOne();
        erasure.work();

        // Erased although still a member, as after a restore: the membership goes and the profile follows.
        PLATFORM.publish("identity-beauty", "account", member, null);
        sync.pull();
        erasure.work();
        relay.send();
        assertThat(count("partner_member WHERE subject = '" + member + "'")).isZero();
        assertThat(PLATFORM.last("companies.profile.changed", salon).get("payload").get("members").size()).isZero();
    }

    @Test
    void completedErasuresAreSentAgainWhenMarkedAfterAPlatformRestore() throws Exception {
        String consumer = subject("consumer");
        device(consumer, UUID.randomUUID(), token());
        PLATFORM.publish("identity-beauty", "account", consumer, null);
        sync.pull();
        erasure.work();
        relay.send();
        assertThat(count("global_erasure_log WHERE subject = '" + consumer + "' AND NOT replay")).isOne();
        PLATFORM.received.clear();
        erasure.work();
        relay.send();
        assertThat(PLATFORM.ofType("identity.account.erased")).as("nothing is replayed unasked").isEmpty();

        for (int round = 1; round <= 2; round++) {
            PLATFORM.received.clear();
            jdbc.sql("UPDATE global_erasure_log SET replay = true WHERE subject = ?").param(consumer).update();
            erasure.work();
            erasure.work();
            relay.send();
            assertThat(PLATFORM.ofType("identity.account.erased")).singleElement().satisfies(e -> {
                assertThat(e.get("aggregateId").asString()).isEqualTo(consumer);
                assertThat(e.get("payload").get("subject").asString()).isEqualTo(consumer);
            });
        }
        assertThat(count("global_erasure_log WHERE replay")).isZero();
    }

    @Test
    void backfillResumesAndReconciliationRepairs() throws Exception {
        for (int i = 0; i < 5; i++) {
            jdbc.sql("INSERT INTO control_operator (subject, display_name, role, active, invited_by) "
                    + "VALUES (?, 'Seed', 'analyst', true, 'seed')").param("seed-" + i).update();
        }
        jdbc.sql("DELETE FROM global_outbox").update();
        PLATFORM.received.clear();
        while (backfill.step()) {
            relay.send();
        }
        relay.send();
        assertThat(backfill.complete()).isTrue();
        long operators = count("control_operator");
        assertThat(PLATFORM.ofType("identity.operator.state")).hasSize((int) operators);
        assertThat(jdbc.sql("SELECT processed FROM global_backfill WHERE kind = 'operator'").query(Long.class)
                .single()).isEqualTo(operators);
        assertThat(backfill.step()).as("finished work is not repeated").isFalse();

        PLATFORM.answers.put("OPERATOR",
                "{\"missing\":[\"seed-0\"],\"different\":[\"seed-1\"],\"extra\":[\"gone\"],\"erased\":[]}");
        PLATFORM.received.clear();
        var reports = reconciliation.run();
        relay.send();
        var report = reports.stream().filter(r -> r.kind().equals("OPERATOR")).findFirst().orElseThrow();
        assertThat(report.local()).isEqualTo(operators);
        assertThat(report.checksum()).hasSize(64);
        assertThat(report.matches()).isFalse();
        assertThat(PLATFORM.ofType("identity.operator.state")).extracting(e -> e.get("aggregateId").asString())
                .contains("seed-0", "seed-1", "gone");
        assertThat(PLATFORM.last("identity.operator.state", "gone").get("deleted").asBoolean()).isTrue();
        assertThat(reconciliation.run()).filteredOn(r -> r.kind().equals("OPERATOR"))
                .allSatisfy(r -> assertThat(r.matches()).isTrue());
    }

    private static void drain(PushWorker worker) {
        worker.cycle();
        while (worker.deliverOne()) {
            // Everything that is due.
        }
    }

    private void city(String slug, String zone, boolean active) {
        PLATFORM.publish("cities", "city", CityIds.of(slug).toString(),
                "{\"slug\":\"" + slug + "\",\"timeZone\":\"" + zone + "\",\"active\":" + active + "}");
    }

    private long count(String from) {
        return jdbc.sql("SELECT count(*) FROM " + from).query(Long.class).single();
    }

    private static String subject(String prefix) {
        return prefix + "-" + UUID.randomUUID();
    }

    private static String token() {
        return "token-" + UUID.randomUUID() + UUID.randomUUID();
    }

    private void booking(String consumer, String salon, String status) {
        UUID service = UUID.randomUUID();
        jdbc.sql("""
                INSERT INTO service_offer (id, partner_id, category_id, city, title_ru, price_type, price_from_tenge,
                    duration_minutes)
                VALUES (?, ?::uuid, '00000000-0000-4000-8000-000000000101', 'almaty', 'Cut', 'fixed', 1000, 30)""")
                .params(service, salon).update();
        jdbc.sql("""
                INSERT INTO appointment_request (id, service_id, partner_id, consumer_subject, service_title_ru,
                    partner_name, city, price_type, price_from_tenge, currency, duration_minutes, slot_start,
                    slot_end, status, idempotency_key, client_name, client_contact_source)
                VALUES (gen_random_uuid(), ?, ?::uuid, ?, 'Cut', 'Salon', 'almaty', 'fixed', 1000, 'KZT', 30,
                    now() + interval '2 days', now() + interval '2 days 30 minutes', ?, ?, 'Synthetic', 'account')""")
                .params(service, salon, consumer, status, UUID.randomUUID().toString()).update();
    }

    /** The new salon's id, or the error code of a refusal. */
    private String salon(String city, String member, int expected) throws Exception {
        JsonNode body = perform(post("/api/v1/control/partners").with(control()).contentType("application/json")
                .content("{\"name\":\"Salon\",\"city\":\"" + city + "\",\"memberSubject\":\"" + member + "\"}"),
                expected);
        return body.get(expected == 201 ? "id" : "code").asString();
    }

    private void device(String subject, UUID installation, String token) throws Exception {
        perform(put("/api/v1/notifications/devices").with(as(subject, "consumer", "client"))
                .contentType("application/json").content("{\"app\":\"client\",\"installationId\":\"" + installation
                        + "\",\"platform\":\"android\",\"token\":\"" + token + "\",\"locale\":\"ru\"}"), 204);
    }

    private JsonNode perform(MockHttpServletRequestBuilder request, int expected) throws Exception {
        var response = mvc.perform(request).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isEqualTo(expected);
        String body = response.getContentAsString();
        return body.isEmpty() ? null : PlatformStub.JSON.readTree(body);
    }

    private static JwtRequestPostProcessor control() {
        return jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private static JwtRequestPostProcessor as(String subject, String role, String app) {
        return jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-" + app))
                .authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }
}
