package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;

import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.homeservices.account.application.AccountDeletionService;
import com.zangar.homeservices.account.domain.IdentityAdminClient;
import com.zangar.homeservices.realtime.application.RealtimeDispatcher;
import com.zangar.homeservices.realtime.application.RealtimeSessions;
import com.zangar.homeservices.realtime.application.SignalSink;
import com.zangar.homeservices.shared.ReadCopySync;
import com.zangar.homeservices.shared.ShardRules;
import com.zangar.homeservices.trust.infrastructure.FraudRepository;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import tools.jackson.databind.JsonNode;

/** One instance serving two home shards on two PostgreSQL servers: every request reaches its own shard. */
@SpringBootTest(properties = {"zangar.control.bootstrap-super-admins=ctl", "zangar.routing.replication=PT1H"})
@AutoConfigureMockMvc
@DirtiesContext
class ShardedApiTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        List.of(new String[] {"DB_URL", "jdbc:postgresql://127.0.0.1:1/unused"}, new String[] {"DB_USER", "unused"},
                        new String[] {"DB_PASSWORD", "unused"}, new String[] {"zangar.routing.enabled", "true"},
                        new String[] {"zangar.routing.primary-shard", "home-1"},
                        new String[] {"zangar.routing.snapshot-file", CLUSTER.snapshot.toString()},
                        new String[] {"zangar.routing.signing-key", RoutedCluster.SIGNING_KEY},
                        new String[] {"zangar.routing.refresh", "PT0.2S"},
                        new String[] {"TEST_SHARD_USER", RoutedCluster.RUNTIME_USER},
                        new String[] {"TEST_SHARD_PASSWORD", RoutedCluster.RUNTIME_PASSWORD},
                        new String[] {"spring.flyway.enabled", "false"},
                        new String[] {"OIDC_ISSUER", "https://issuer.test"}, new String[] {"OIDC_AUDIENCE", "zangar-api"},
                        new String[] {"OIDC_JWK_SET_URI", "http://localhost:9/jwks"})
                .forEach(pair -> r.add(pair[0], () -> pair[1]));
    }

    @Autowired MockMvc mvc;
    @Autowired ReadCopySync sync;
    @Autowired io.micrometer.core.instrument.MeterRegistry meters;
    @Autowired RealtimeSessions sessions;
    @Autowired RealtimeDispatcher dispatcher;
    @Autowired AccountDeletionService accounts;
    @Autowired FraudRepository fraud;
    @MockitoBean SignalSink signals;
    @MockitoBean IdentityAdminClient identities;
    @Autowired RequestMappingHandlerMapping requestMappingHandlerMapping;

    private final JdbcTemplate first = CLUSTER.sql;
    private final JdbcTemplate second = new JdbcTemplate(SECOND.owner());
    private final ShardConnector connector =
            shard -> shard.code().equals("home-2") ? SECOND.owner() : CLUSTER.owner;
    private int hour;

    private record Offer(String service, String business, String consumer) { }

    @Test
    void everyEndpointHasExactlyOneShardRule() {
        ShardRules rules = ShardRules.load();
        List<String> mapped = new ArrayList<>();
        requestMappingHandlerMapping.getHandlerMethods().forEach((info, method) -> {
            if (method.getBeanType().getName().startsWith("com.zangar.homeservices")) {
                info.getMethodsCondition().getMethods().forEach(verb -> info.getPatternValues()
                        .forEach(pattern -> mapped.add(verb.name() + " " + pattern)));
            }
        });
        assertThat(rules.all().keySet()).containsExactlyInAnyOrderElementsOf(mapped);
    }

    @Test
    void oneInstanceServesAMovedCityAndTheOthers() throws Exception {
        Offer moving = offer("almaty");
        Offer staying = offer("astana");
        String consumer = moving.consumer();
        String old = json(ok(book(moving.service(), consumer))).get("id").asString();
        String home = json(ok(book(staying.service(), consumer))).get("id").asString();
        ok(profile(consumer, "Aigerim"));

        // Row-level security costs index-only scans, so it stays off until a city takes part in a move.
        String hiding = "SELECT count(*) FROM pg_class c JOIN pg_policy p ON p.polrelid = c.oid "
                + "WHERE p.polname = 'zr_served' AND c.relrowsecurity";
        assertThat(first.queryForObject(hiding, Integer.class)).isZero();

        TablePlan plan = TablePlan.load(CLUSTER.owner, "home");
        CityMigrator migrator = new CityMigrator(CLUSTER.platform, connector, step -> { });
        CityMigrator.Result moved = migrator.migrate(new CityMigrator.Request(plan, CityIds.of("almaty"),
                SECOND.logicalShard(), false, false));
        for (var shard : List.of(first, second)) {
            assertThat(shard.queryForObject(hiding, Integer.class)).isGreaterThan(20);
        }
        second.execute("SELECT home_replica_become_copy()");
        first.execute("SELECT home_replica_register('home-2')");
        publish();
        drain();
        // The queue of a peer is a metric, measured by the replication round itself.
        ReflectionTestUtils.invokeMethod(sync, "sweep");
        assertThat(meters.get("zangar.routing.replica.queue").tag("peer", "home-2").gauge().value()).isZero();

        String cursor = json(ok(get("/api/v1/realtime/events").with(client(consumer)))).get("cursor").asString();
        assertThat(cursor).contains("_");

        // New orders of the moved city are written on the new shard, the others stay.
        String fresh = json(ok(book(moving.service(), consumer))).get("id").asString();
        assertThat(count(second, fresh)).isOne();
        assertThat(count(first, fresh)).isZero();
        String kept = json(ok(book(staying.service(), consumer))).get("id").asString();
        assertThat(count(first, kept)).isOne();
        for (String order : List.of(old, home, fresh, kept)) {
            ok(get("/api/v1/booking-requests/" + order).with(client(consumer)));
            ok(get("/api/v1/me/orders/" + order).with(client(consumer)));
        }

        // Each business works in its own shard; an order changed after the move shows its live state once.
        ok(post("/api/v1/partner/booking-requests/" + old + "/confirm").with(business(moving.business())));
        ok(post("/api/v1/partner/booking-requests/" + kept + "/confirm").with(business(staying.business())));
        assertThat(ids(json(ok(get("/api/v1/partner/booking-requests").with(business(moving.business()))))))
                .containsExactlyInAnyOrder(old, fresh);
        JsonNode mine = json(ok(get("/api/v1/booking-requests").with(client(consumer))));
        assertThat(ids(mine)).containsExactly(kept, fresh, home, old);
        JsonNode page = json(ok(get("/api/v1/me/orders?limit=3").with(client(consumer))));
        assertThat(ids(page.get("items"))).containsExactly(kept, fresh, home);
        assertThat(page.get("total").asInt()).isEqualTo(4);
        assertThat(page.get("counts").get("active").asInt()).isEqualTo(4);
        JsonNode rest = json(ok(get("/api/v1/me/orders?limit=3&cursor=" + page.get("nextCursor").asString())
                .with(client(consumer))));
        assertThat(ids(rest.get("items"))).containsExactly(old);
        assertThat(rest.get("nextCursor").isNull()).isTrue();

        // The reconnecting client gets what happened on both shards, and the socket feed reads both.
        JsonNode replay = json(ok(get("/api/v1/realtime/events?cursor=" + cursor).with(client(consumer))));
        assertThat(replay.get("reset").asBoolean()).isFalse();
        assertThat(replay.get("events").toString()).contains(fresh, kept);
        sessions.open("socket", () -> { });
        sessions.authenticate("socket", new org.springframework.security.oauth2.server.resource.authentication
                .JwtAuthenticationToken(org.springframework.security.oauth2.jwt.Jwt.withTokenValue("t")
                        .header("alg", "none").subject(consumer).claim("azp", "zangar-client")
                        .expiresAt(Instant.now().plusSeconds(600)).build(),
                List.of(new SimpleGrantedAuthority("ROLE_consumer"))));
        sessions.subscribed("socket");
        dispatcher.begin();
        String live = json(ok(book(moving.service(), consumer))).get("id").asString();
        String liveHome = json(ok(book(staying.service(), consumer))).get("id").asString();
        dispatcher.dispatch();
        org.mockito.Mockito.verify(signals, org.mockito.Mockito.atLeast(2)).send(org.mockito.ArgumentMatchers.eq("socket"),
                org.mockito.ArgumentMatchers.eq(consumer), org.mockito.ArgumentMatchers.argThat(
                        signal -> signal.toString().contains(live) || signal.toString().contains(liveHome)));
        sessions.remove("socket");

        // Control sees every city once.
        JsonNode control = json(ok(get("/api/v1/control/booking-requests").with(BookingApiTest.control())));
        assertThat(ids(control)).containsExactly(liveHome, live, kept, fresh, home, old);
        JsonNode orders = json(ok(get("/api/v1/control/orders?size=3&page=2").with(BookingApiTest.control())));
        assertThat(orders.get("total").asInt()).isEqualTo(6);
        assertThat(orders.get("summary").get("all").asInt()).isEqualTo(6);
        assertThat(ids(orders.get("items"))).containsExactly(fresh, home, old);
        assertThat(json(ok(get("/api/v1/control/booking-requests/" + fresh + "/events")
                .with(BookingApiTest.control()))).size()).isPositive();
        long buckets = 0;
        for (JsonNode bucket : json(ok(get("/api/v1/control/dashboard").with(BookingApiTest.control())))
                .get("buckets")) {
            buckets += bucket.get("orders").asLong();
        }
        assertThat(buckets).isEqualTo(6);
        for (String path : List.of("disputes", "dispute-cases", "services", "specialists",
                "specialist-requests", "specialist-services", "reviews", "review-complaints", "payments",
                "payments/payouts", "payments/totals", "finance/payments", "finance/payment-returns",
                "finance/refunds", "finance/payouts", "audit-log", "notifications", "home/offers")) {
            ok(get("/api/v1/control/" + path).with(BookingApiTest.control()));
        }
        for (String path : List.of("/api/v1/me/payments", "/api/v1/me/reviews", "/api/v1/me/favorites",
                "/api/v1/me/notifications")) {
            ok(get(path).with(client(consumer)));
        }
        for (String path : List.of("dashboard", "attribution/summary?from=2026-12-01T00:00:00Z&to=2027-01-31T00:00:00Z", "analytics/funnels", "analytics/retention",
                "analytics/summary", "analytics/revenue", "analytics/supply-demand")) {
            ok(get("/api/v1/control/marketing/" + path).with(BookingApiTest.control()));
        }
        // Fraud rules add up one person's orders over both shards, and the retained copies are not counted again.
        assertThat(fraud.observe("client_booking_burst", 6, java.time.OffsetDateTime.now().minusDays(1)))
                .anySatisfy(o -> {
                    assertThat(o.subject()).isEqualTo(consumer);
                    assertThat(o.observed()).isEqualTo(6);
                });
        // A security event is written on the shard that served the action; Control reads every shard's.
        second.update("INSERT INTO security_event (type, severity, result, actor_subject, actor_role, action) "
                + "VALUES ('access_denied', 'LOW', 'DENIED', 'on-second', 'consumer', 'http.get')");
        assertThat(json(ok(get("/api/v1/control/security/events?actor=on-second").with(BookingApiTest.control())))
                .get("total").asInt()).isOne();
        // Counted and paged per shard and added up, however many events there are: newest first across both.
        first.update("INSERT INTO security_event (type, severity, result, actor_subject, actor_role, action, occurred_at) "
                + "VALUES ('access_denied', 'HIGH', 'DENIED', 'on-second', 'consumer', 'older', now() - interval '1 hour')");
        JsonNode both = json(ok(get("/api/v1/control/security/events?actor=on-second&limit=1")
                .with(BookingApiTest.control())));
        assertThat(both.get("total").asInt()).isEqualTo(2);
        assertThat(both.get("items").get(0).get("action").asString()).isEqualTo("http.get");
        assertThat(json(ok(get("/api/v1/control/security/events?actor=on-second&limit=1&offset=1")
                .with(BookingApiTest.control()))).get("items").get(0).get("action").asString()).isEqualTo("older");
        assertThat(json(ok(get("/api/v1/control/security/events?actor=on-second&sort=severity")
                .with(BookingApiTest.control()))).get("items").get(0).get("action").asString()).isEqualTo("older");
        JsonNode summary = json(ok(get("/api/v1/control/security/summary").with(BookingApiTest.control())));
        long counted = first.queryForObject("SELECT count(*) FROM security_event", Long.class)
                + second.queryForObject("SELECT count(*) FROM security_event", Long.class);
        assertThat(summary.get("totalEvents").asLong()).isEqualTo(counted);
        assertThat(mvc.perform(get("/api/v1/control/security/events?offset=10000").with(BookingApiTest.control()))
                .andReturn().getResponse().getStatus()).isEqualTo(400);
        // The company's own figures come from its shard.
        assertThat(json(ok(get("/api/v1/partner/marketing/stats").with(business(moving.business()))))
                .get("orders").get("created").asLong()).isEqualTo(3);
        // A marketing event of an order on the second shard is recorded on the primary, its owner.
        ok(post("/api/v1/booking-requests/" + live + "/cancel").with(client(consumer)));
        assertThat(first.queryForObject("SELECT count(*) FROM mkt_event WHERE dedupe_key = ?", Integer.class,
                "booking-cancelled:" + live)).isOne();
        assertThat(second.queryForObject("SELECT count(*) FROM mkt_event", Integer.class)).isZero();
        // Automation triggers would see one shard only, so nothing is evaluated while there are several.
        assertThat(mvc.perform(post("/api/v1/control/marketing/automations/preview").with(BookingApiTest.control())
                .contentType(org.springframework.http.MediaType.APPLICATION_JSON).content("{}"))
                .andReturn().getResponse().getStatus()).isEqualTo(503);
        // The history of Control changes is a journal each shard writes for itself; Control reads all of it.
        second.update("INSERT INTO control_configuration_event (actor_subject, action, resource_id) "
                + "VALUES ('on-second', 'test.change', 'x')");
        assertThat(json(ok(get("/api/v1/control/configuration-log?actor=on-second")
                .with(BookingApiTest.control()))).get("total").asInt()).isOne();
        ok(get("/api/v1/control/security/roles").with(BookingApiTest.control()));
        ok(get("/api/v1/control/security/deletion-requests").with(BookingApiTest.control()));
        ok(get("/api/v1/services?city=almaty").with(client(consumer)));
        String partner = second.queryForObject("SELECT partner_id::text FROM partner_member WHERE subject = ?",
                String.class, moving.business());
        assertThat(ids(json(ok(get("/api/v1/control/order-history?partnerId=" + partner)
                .with(BookingApiTest.control()))).get("items"))).containsExactlyInAnyOrder(old, fresh, live);

        // Company and person data is written on the primary, and the copy follows.
        ok(profile(consumer, "Dana"));
        drain();
        assertThat(second.queryForObject("SELECT display_name FROM user_profile WHERE subject = ?", String.class,
                consumer)).isEqualTo("Dana");

        // Reports count the rows of every shard once: the same person and company are not counted twice.
        String range = "from=" + BookingApiTest.slot(-30, 0) + "&to=" + BookingApiTest.slot(30, 0);
        range = range.replace("+", "%2B");
        for (String path : List.of("analytics/overview?" + range, "analytics/retention",
                "analytics/reports/preview?type=orders&" + range, "analytics/reports/export?type=orders&" + range,
                "performance?partnerId=" + partner, "events", "dashboard/insights", "clients", "clients/page", "clients/export",
                "clients/" + consumer, "clients/" + consumer + "/feedback", "dispute-cases/export",
                "payments/report?from=2026-12-01&to=2027-01-31", "finance/reconciliation", "finance/export?kind=payments", "reviews/summary",
                "reviews/analytics", "partners")) {
            ok(get(java.net.URI.create("/api/v1/control/" + path)).with(BookingApiTest.control()));
        }
        JsonNode directory = json(ok(get("/api/v1/control/clients").with(BookingApiTest.control())));
        assertThat(directory.size()).isOne();
        assertThat(directory.get(0).get("orders").asInt()).isEqualTo(6);
        JsonNode clients = json(ok(get("/api/v1/control/clients/page?limit=1").with(BookingApiTest.control())));
        assertThat(clients.get("total").asInt()).isOne();
        assertThat(clients.get("items").size()).isOne();
        assertThat(json(ok(get("/api/v1/control/dashboard").with(BookingApiTest.control()))).get("clients").asInt())
                .isOne();
        int offers = 0;
        for (JsonNode company : json(ok(get("/api/v1/control/partners").with(BookingApiTest.control())))) {
            offers += company.get("services").asInt();
        }
        assertThat(offers).isEqualTo(2);

        String leaving = "c-" + UUID.randomUUID();
        ok(profile(leaving, "Leaving"));
        ok(put("/api/v1/me/favorites/" + moving.service()).with(client(leaving)));
        ok(put("/api/v1/me/favorites/" + staying.service()).with(client(leaving)));
        String open = json(ok(book(moving.service(), leaving))).get("id").asString();
        assertThat(mvc.perform(deletion(leaving)).andReturn().getResponse().getStatus()).isEqualTo(409);
        ok(post("/api/v1/booking-requests/" + open + "/cancel").with(client(leaving)));
        ok(deletion(leaving));
        first.update("UPDATE account_deletion_request SET requested_at = requested_at - interval '60 days', "
                + "scheduled_for = scheduled_for - interval '60 days' WHERE subject = ?", leaving);
        assertThat((Integer) ReflectionTestUtils.invokeMethod(accounts, "executeDue")).isOne();
        drain();
        for (JdbcTemplate shard : List.of(first, second)) {
            assertThat(shard.queryForObject("SELECT count(*) FROM user_profile WHERE subject = ?", Integer.class,
                    leaving)).isZero();
        }
        assertThat(second.queryForObject("SELECT count(*) FROM user_favorite WHERE subject = ?", Integer.class,
                leaving)).isZero();
        // The orders are business records and stay.
        assertThat(count(second, open)).isOne();

        migrator.reverse(moved.migrationId(), plan);
        publish();
        // The erasure is not undone by the retained copy the first shard kept of the moved city.
        assertThat(first.queryForObject("SELECT count(*) FROM user_favorite WHERE subject = ?", Integer.class,
                leaving)).isZero();
        assertThat(ids(json(ok(get("/api/v1/booking-requests").with(client(consumer))))))
                .containsExactly(liveHome, live, kept, fresh, home, old);
        ok(book(moving.service(), consumer));
    }

    private static MockHttpServletRequestBuilder deletion(String consumer) {
        return post("/api/v1/me/account-deletion").with(client(consumer)).contentType("application/json")
                .content("{\"confirm\":true}");
    }

    private void drain() {
        while (sync.send("home-2") > 0) {
            assertThat(first.queryForObject("SELECT count(*) FROM home_replica_queue", Integer.class))
                    .isLessThan(100_000);
        }
    }

    private static void publish() throws InterruptedException {
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        Thread.sleep(400);
    }

    private Offer offer(String city) throws Exception {
        String biz = "biz-" + UUID.randomUUID();
        ok(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"M " + biz + "\",\"memberSubject\":\"" + biz + "\"}"));
        first.update("UPDATE partner SET city = ? WHERE id = (SELECT partner_id FROM partner_member WHERE subject = ?)",
                city, biz);
        ok(post("/api/v1/partner/specialists").with(business(biz)).contentType("application/json")
                .content("{\"name\":\"Master\"}"));
        String service = json(ok(post("/api/v1/partner/services").with(business(biz)).contentType("application/json")
                .content("{\"city\":\"" + city + "\",\"title\":\"Tap\",\"summary\":\"Swap\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":6000,"
                        + "\"masterName\":\"Almat\",\"workStart\":\"09:00\",\"workEnd\":\"21:00\","
                        + "\"slotMinutes\":60}"))).get("id").asString();
        return new Offer(service, biz, "c-" + UUID.randomUUID());
    }

    private MockHttpServletRequestBuilder book(String service, String consumer) {
        int slot = hour++;
        return post("/api/v1/booking-requests").with(client(consumer))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + service + "\",\"slot\":\""
                        + BookingApiTest.slot(3 + slot / 10, 9 + slot % 10) + "\",\"street\":\"Abay 1\","
                        + "\"apartment\":\"1\"}");
    }

    private static MockHttpServletRequestBuilder profile(String subject, String name) {
        return put("/api/v1/me/profile").with(client(subject)).contentType("application/json")
                .content("{\"displayName\":\"" + name + "\"}");
    }

    private static org.springframework.test.web.servlet.request.RequestPostProcessor business(String subject) {
        return BookingApiTest.as(subject, "business");
    }

    private static JwtRequestPostProcessor client(String subject) {
        return jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-client"))
                .authorities(new SimpleGrantedAuthority("ROLE_consumer"));
    }

    private String ok(MockHttpServletRequestBuilder request) throws Exception {
        var result = mvc.perform(request).andReturn();
        var response = result.getResponse();
        assertThat(response.getStatus()).as("%s %s %s %s", result.getRequest().getMethod(),
                        result.getRequest().getRequestURI(), response.getContentAsString(),
                        String.valueOf(result.getResolvedException()))
                .isBetween(200, 299);
        return response.getContentAsString();
    }

    private static JsonNode json(String body) {
        return BookingApiTest.JSON.readTree(body);
    }

    private static List<String> ids(JsonNode items) {
        List<String> ids = new ArrayList<>();
        items.forEach(item -> ids.add(item.get("id").asString()));
        return ids;
    }

    private static int count(JdbcTemplate db, String order) {
        return db.queryForObject("SELECT count(*) FROM booking_request WHERE id = ?", Integer.class,
                UUID.fromString(order));
    }
}
