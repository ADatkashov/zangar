package com.zangar.beauty;

import static com.zangar.beauty.BookingTestBase.BARBER;
import static org.assertj.core.api.Assertions.assertThat;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.beauty.notifications.domain.PushProvider;
import com.zangar.beauty.notifications.infrastructure.PushWorker;
import com.zangar.beauty.shared.GlobalReplicator;
import com.zangar.beauty.shared.Routed;
import com.zangar.beauty.shared.Shards;
import com.zangar.dbrouting.admin.RouteAdmin;
import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.registry.CityIds;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.time.Duration;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ApplicationContext;
import org.springframework.context.annotation.Import;
import org.springframework.core.annotation.AnnotatedElementUtils;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.web.servlet.mvc.method.annotation.RequestMappingHandlerMapping;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * One Beauty instance over two PostgreSQL servers, driven through the HTTP API: a city moves to the second shard, every
 * role keeps working with it, and it comes back. The first shard keeps retained copies of the moved rows, so a request
 * answered by the wrong database shows as stale or duplicated data.
 */
@SpringBootTest(properties = {"zangar.control.bootstrap-super-admins=ctl-1", "zangar.routing.replication=PT1H"})
@AutoConfigureMockMvc
@DirtiesContext
@Import(TestFeatureFlags.class)
class ShardRoutingApiTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();
    private static final ObjectMapper JSON = new ObjectMapper();
    private static final ZoneId ZONE = ZoneId.of("Asia/Almaty");

    static {
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        r.add("DB_URL", () -> "jdbc:postgresql://127.0.0.1:1/unused");
        r.add("DB_USER", () -> "unused");
        r.add("DB_PASSWORD", () -> "unused");
        r.add("zangar.routing.enabled", () -> "true");
        r.add("zangar.routing.primary-shard", () -> "beauty-1");
        r.add("zangar.routing.snapshot-file", () -> CLUSTER.snapshot.toString());
        r.add("zangar.routing.signing-key", () -> RoutedCluster.SIGNING_KEY);
        r.add("zangar.routing.refresh", () -> "PT0.2S");
        r.add("TEST_SHARD_USER", () -> RoutedCluster.RUNTIME_USER);
        r.add("TEST_SHARD_PASSWORD", () -> RoutedCluster.RUNTIME_PASSWORD);
        r.add("spring.flyway.enabled", () -> "false");
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
    }

    @Autowired MockMvc mvc;
    @Autowired ApplicationContext context;
    @Autowired Shards shards;
    @Autowired GlobalReplicator replicator;
    @Autowired JdbcClient jdbc;

    private final JdbcTemplate first = CLUSTER.sql;
    private final JdbcTemplate second = new JdbcTemplate(SECOND.owner());
    private final ShardConnector connector =
            shard -> shard.code().equals("beauty-2") ? SECOND.owner() : CLUSTER.owner;

    private record Salon(String id, String biz, String service, String specialist, String city) { }

    private static final class Pushes implements PushProvider {
        final List<String> targets = new ArrayList<>();

        @Override
        public Result send(String token, String locale, Map<String, String> data) {
            targets.add(data.get("app") + ":" + data.get("targetId"));
            return Result.SENT;
        }
    }

    @Test
    void everyEndpointSaysHowItFindsItsShard() {
        var mapping = context.getBean("requestMappingHandlerMapping", RequestMappingHandlerMapping.class);
        var unrouted = mapping.getHandlerMethods().values().stream()
                .filter(h -> h.getBeanType().getName().startsWith("com.zangar.beauty"))
                .filter(h -> !AnnotatedElementUtils.hasAnnotation(h.getMethod(), Routed.class)
                        && !AnnotatedElementUtils.hasAnnotation(h.getBeanType(), Routed.class))
                .map(h -> h.getShortLogMessage()).toList();
        assertThat(unrouted).isEmpty();
    }

    @Test
    void aMovedCityIsServedByItsNewShardForEveryRoleAndReturns() throws Exception {
        // ---- both cities on the first shard ----
        Salon moving = salon("Alma", "almaty", "biz-almaty");
        Salon staying = salon("Nura", "astana", "biz-astana");
        String consumer = "consumer-1";
        String kept = "key-kept-" + UUID.randomUUID();
        String inMoving = created(booking(consumer, moving, "10:00", kept)).get("id").asString();
        String inStaying = created(booking(consumer, staying, "12:00", key())).get("id").asString();
        device(consumer, "consumer", "client");
        device("biz-almaty", "business", "business");
        ok(put("/api/v1/consumer/favorites/salons/" + moving.id()).with(as(consumer, "consumer")));
        ok(put("/api/v1/consumer/favorites/salons/" + staying.id()).with(as(consumer, "consumer")));
        String proCode = ok(post("/api/v1/partner/specialists/" + moving.specialist() + "/invite")
                .with(as(moving.biz(), "business"))).get("code").asString();
        ok(accept("pro-1", proCode));
        ok(get("/actuator/health"));
        ok(put("/api/v1/partner/specialists/" + moving.specialist() + "/schedule")
                .with(as(moving.biz(), "business")).contentType("application/json")
                .content("{\"days\":[{\"weekday\":1,\"startTime\":\"09:00\",\"endTime\":\"18:00\"},"
                        + "{\"weekday\":2,\"startTime\":\"09:00\",\"endTime\":\"18:00\"},{\"weekday\":3,\"startTime\":\"09:00\",\"endTime\":\"20:00\"},"
                        + "{\"weekday\":4,\"startTime\":\"09:00\",\"endTime\":\"20:00\"},{\"weekday\":5,\"startTime\":\"09:00\",\"endTime\":\"20:00\"},"
                        + "{\"weekday\":6,\"startTime\":\"09:00\",\"endTime\":\"20:00\"},{\"weekday\":7,\"startTime\":\"09:00\",\"endTime\":\"20:00\"}],"
                        + "\"breaks\":[{\"weekday\":1,\"startTime\":\"13:00\",\"endTime\":\"13:30\"}]}"));

        first.update("UPDATE appointment_request SET client_name = 'Aigerim', client_contact_source = 'account' "
                + "WHERE consumer_subject = ?", consumer);

        // ---- move ----
        CityMigrator.Result moved = migrator().migrate(new CityMigrator.Request(TablePlan.load(CLUSTER.owner, "beauty"),
                CityIds.of("almaty"), SECOND.logicalShard(), false, false));
        assertThat(moved.reached()).isEqualTo(CityMigrator.Step.SWITCHED);
        publish();
        assertThat(second.queryForObject("SELECT count(*) FROM specialist_schedule", Integer.class)).isEqualTo(7);
        assertThat(second.queryForObject("SELECT count(*) FROM specialist_break", Integer.class)).isOne();
        assertThat(read("/api/v1/pro/schedule", "pro-1", "pro").get("days").size()).isEqualTo(7);
        assertThat(read("/api/v1/partner/specialists/" + moving.specialist() + "/schedule", moving.biz(), "business")
                .get("breaks").size()).isOne();
        read("/api/v1/public/salons/" + moving.id() + "/specialists?serviceIds=" + moving.service(), consumer, "consumer");

        // ---- the client ----
        assertThat(ids(read("/api/v1/consumer/appointments", consumer, "consumer"))).containsExactly(inStaying, inMoving);
        for (int page = 0; page < 2; page++) {
            var one = mvc.perform(get("/api/v1/consumer/appointments?size=1&page=" + page)
                    .with(as(consumer, "consumer"))).andExpect(status().isOk()).andReturn().getResponse();
            assertThat(one.getHeader("X-Has-Next")).isEqualTo(Boolean.toString(page == 0));
            assertThat(ids(JSON.readTree(one.getContentAsString()))).containsExactly(page == 0 ? inStaying : inMoving);
        }
        assertThat(read("/api/v1/consumer/appointments/" + inMoving, consumer, "consumer").get("status").asString())
                .isEqualTo("pending");
        assertThat(created(booking(consumer, moving, "10:00", kept)).get("id").asString())
                .as("a replayed key returns the appointment that moved").isEqualTo(inMoving);
        mvc.perform(booking(consumer, moving, "11:00", kept)).andExpect(status().is(422));
        // The block lives on the primary and closes a salon of either shard.
        var operator = jwt().jwt(j -> j.subject("ctl-1").audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
        ok(post("/api/v1/control/clients/" + consumer + "/block").with(operator).contentType("application/json")
                .content("{\"reason\":\"no-shows\"}"));
        mvc.perform(booking(consumer, moving, "18:00", key())).andExpect(status().isForbidden());
        mvc.perform(booking(consumer, staying, "18:00", key())).andExpect(status().isForbidden());
        mvc.perform(post("/api/v1/control/clients/" + consumer + "/unblock").with(operator))
                .andExpect(status().isNoContent());
        mvc.perform(booking(consumer, staying, "10:00", key())).andExpect(status().isConflict());
        mvc.perform(booking(consumer, moving, "12:00", key())).andExpect(status().isConflict());
        String newInMoving = created(booking(consumer, moving, "14:00", key())).get("id").asString();
        assertThat(count(second, "appointment_request", newInMoving)).isOne();
        assertThat(count(first, "appointment_request", newInMoving)).isZero();
        String newInStaying = created(booking(consumer, staying, "16:00", key())).get("id").asString();
        assertThat(count(second, "appointment_request", newInStaying)).isZero();
        mvc.perform(post("/api/v1/consumer/appointments/" + newInStaying + "/reschedule").with(as(consumer, "consumer"))
                .contentType("application/json").content("{\"slotStart\":\"" + slot("14:00") + "\"}"))
                .andExpect(status().isConflict());
        mvc.perform(post("/api/v1/partner/appointments/" + newInMoving + "/reschedule")
                .with(as(moving.biz(), "business")).contentType("application/json")
                .content("{\"slotStart\":\"" + slot("12:00") + "\"}")).andExpect(status().isConflict());

        assertThat(read("/api/v1/public/salons?city=almaty", consumer, "consumer").get("total").asInt()).isOne();
        assertThat(read("/api/v1/public/salons/" + moving.id(), consumer, "consumer").get("salon")).isNotNull();
        assertThat(read("/api/v1/catalog/services?city=almaty", consumer, "consumer").get("total").asInt()).isOne();
        assertThat(read("/api/v1/catalog/services/" + moving.service(), consumer, "consumer").get("city").asString())
                .isEqualTo("almaty");
        read("/api/v1/catalog/services/" + moving.service() + "/slots?date=" + day(), consumer, "consumer");
        assertThat(read("/api/v1/public/categories", consumer, "consumer").size()).isPositive();
        assertThat(read("/api/v1/consumer/favorites/salons", consumer, "consumer").size()).isEqualTo(2);
        ok(delete("/api/v1/consumer/favorites/salons/" + moving.id()).with(as(consumer, "consumer")));
        assertThat(read("/api/v1/consumer/favorites/salons", consumer, "consumer").size())
                .as("the retained copy of the removed favorite does not come back").isOne();

        // ---- the salon and the specialist ----
        assertThat(read("/api/v1/partner/me", moving.biz(), "business").get("id").asString()).isEqualTo(moving.id());
        assertThat(read("/api/v1/partner/appointments", moving.biz(), "business").size()).isEqualTo(2);
        ok(post("/api/v1/partner/appointments/" + inMoving + "/confirm").with(as(moving.biz(), "business")));
        ok(post("/api/v1/partner/appointments/" + inMoving + "/assign").with(as(moving.biz(), "business"))
                .contentType("application/json").content("{\"specialistId\":\"" + moving.specialist() + "\"}"));
        second.update("UPDATE appointment_request SET slot_start = now() - interval '2 hours', "
                + "slot_end = now() - interval '1 hour' WHERE id = ?", UUID.fromString(inMoving));
        for (String action : List.of("start", "complete")) {
            ok(post("/api/v1/partner/appointments/" + inMoving + "/" + action).with(as(moving.biz(), "business")));
        }
        ok(put("/api/v1/consumer/appointments/" + inMoving + "/payment").with(as(consumer, "consumer"))
                .contentType("application/json").content("{\"method\":\"cash\"}"));
        ok(post("/api/v1/consumer/appointments/" + inMoving + "/confirm-completion").with(as(consumer, "consumer")));
        String review = created(post("/api/v1/consumer/appointments/" + inMoving + "/review")
                .with(as(consumer, "consumer")).contentType("application/json").content("{\"rating\":5}"))
                .get("id").asString();
        assertThat(read("/api/v1/pro/me", "pro-1", "pro")).isNotNull();
        read("/api/v1/pro/appointments", "pro-1", "pro");
        read("/api/v1/partner/notifications", moving.biz(), "business");
        ok(post("/api/v1/partner/notifications/read").with(as(moving.biz(), "business")));
        assertThat(read("/api/v1/partner/notifications", moving.biz(), "business").get("unread").asInt()).isZero();

        // Known limit: the visit is completed, but its retained copy on the first shard still says it is live, so that
        // database's own constraint refuses the time there (docs/database/CITY_MOVE_RUNBOOK.md).
        mvc.perform(booking(consumer, staying, "10:00", key())).andExpect(status().isConflict());

        // ---- one account, one salon, across shards ----
        mvc.perform(partnerCreate("Twin", "astana", moving.biz())).andExpect(status().isConflict());
        String secondCode = ok(post("/api/v1/partner/specialists/" + staying.specialist() + "/invite")
                .with(as(staying.biz(), "business"))).get("code").asString();
        mvc.perform(accept("pro-1", secondCode)).andExpect(status().isConflict());
        mvc.perform(accept("pro-2", "WRONGCODE")).andExpect(status().isNotFound());
        assertThat(first.queryForObject("SELECT count(*) FROM specialist_invite_failure", Integer.class)).isOne();
        assertThat(second.queryForObject("SELECT count(*) FROM specialist_invite_failure", Integer.class)).isZero();

        // ---- notifications of both shards ----
        JsonNode feed = read("/api/v1/me/notifications", consumer, "consumer");
        assertThat(feed.get("unread").asInt()).isPositive();
        ok(post("/api/v1/me/notifications/read").with(as(consumer, "consumer")));
        assertThat(read("/api/v1/me/notifications", consumer, "consumer").get("unread").asInt()).isZero();

        // A device registered now reaches the second shard, whose own trigger queues the push.
        device("consumer-2", "consumer", "client");
        assertThat(second.queryForObject("SELECT count(*) FROM notification_device WHERE subject = 'consumer-2'",
                Integer.class)).isOne();
        String other = created(booking("consumer-2", moving, "17:00", key())).get("id").asString();
        ok(post("/api/v1/partner/appointments/" + other + "/confirm").with(as(moving.biz(), "business")));
        Pushes pushes = new Pushes();
        PushWorker worker = new PushWorker(jdbc, pushes, new SimpleMeterRegistry(), shards, replicator);
        worker.cycle();
        assertThat(pushes.targets).contains("client:" + other);
        ok(delete("/api/v1/notifications/devices?app=client&installationId=" + installation("consumer-2"))
                .with(app("consumer-2", "consumer", "client")));
        assertThat(second.queryForObject("SELECT count(*) FROM notification_device WHERE subject = 'consumer-2'",
                Integer.class)).isZero();

        // ---- the client's changes, finance and contact erasure across shards ----
        JsonNode start = read("/api/v1/consumer/realtime/events", consumer, "consumer");
        assertThat(start.get("cursor").asString().split("\\.")).hasSize(2);
        JsonNode changes = read("/api/v1/consumer/realtime/events?cursor=0.0", consumer, "consumer");
        assertThat(changes.get("events").size()).isPositive();
        assertThat(read("/api/v1/consumer/realtime/events?cursor=0", consumer, "consumer").get("reset").asBoolean())
                .isTrue();
        read("/api/v1/partner/reports/finance", moving.biz(), "business");
        first.update("UPDATE appointment_request SET client_name = 'Aigerim', client_contact_source = 'account' "
                + "WHERE consumer_subject = ? AND city = 'astana'", consumer);
        second.update("UPDATE appointment_request SET client_name = 'Aigerim', client_contact_source = 'account' "
                + "WHERE consumer_subject = ?", consumer);
        ok(delete("/api/v1/consumer/client-contact").with(as(consumer, "consumer")));
        for (JdbcTemplate shard : List.of(first, second)) {
            assertThat(shard.queryForObject("SELECT count(*) FROM appointment_request "
                    + "WHERE client_contact_source IS NOT NULL", Integer.class)).isZero();
        }

        // ---- Control ----
        JsonNode analytics = control("/api/v1/control/analytics?from=" + LocalDate.now().minusDays(2)
                + "&to=" + LocalDate.now().plusDays(20));
        assertThat(analytics.get("uniqueClients").asInt()).as("a client of two shards is one client").isOne();
        assertThat(analytics.get("topSalons").size()).isEqualTo(2);
        int counted = 0;
        for (JsonNode day : analytics.get("days")) {
            counted += day.get("appointments").asInt();
        }
        assertThat(counted).isEqualTo(5);
        assertThat(control("/api/v1/control/partners").get("total").asInt()).isEqualTo(2);
        JsonNode pageTwo = control("/api/v1/control/partners?page=1&size=1");
        assertThat(pageTwo.get("items").get(0).get("name").asString()).isEqualTo("Nura");
        assertThat(control("/api/v1/control/partners?city=almaty").get("total").asInt()).isOne();
        assertThat(control("/api/v1/control/partners/" + moving.id()).get("partner")).isNotNull();
        assertThat(control("/api/v1/control/appointments").get("total").asInt()).isEqualTo(5);
        assertThat(control("/api/v1/control/appointments?city=almaty").get("total").asInt()).isEqualTo(3);
        control("/api/v1/control/appointments/" + newInMoving);
        assertThat(control("/api/v1/control/reviews").get("total").asInt()).isOne();
        ok(put("/api/v1/control/reviews/" + review + "/publication").with(controlUser())
                .contentType("application/json").content("{\"published\":false}"));
        JsonNode summary = control("/api/v1/control/summary?from=" + day() + "&to=" + day());
        assertThat(summary.get("partners").asInt()).isEqualTo(2);
        assertThat(summary.get("appointmentsTotal").asInt()).as("the finished visit was moved to today").isEqualTo(4);
        assertThat(summary.get("unpublishedReviews").asInt()).isOne();
        ok(post("/api/v1/control/partners/" + moving.id() + "/suspend").with(controlUser())
                .contentType("application/json").content("{\"reason\":\"check\"}"));
        ok(post("/api/v1/control/partners/" + moving.id() + "/restore").with(controlUser())
                .contentType("application/json").content("{\"reason\":\"done\"}"));
        assertThat(control("/api/v1/control/audit-log?targetId=" + moving.id()).get("total").asInt()).isEqualTo(3);
        ok(post("/api/v1/control/admins").with(controlUser()).contentType("application/json")
                .content("{\"subject\":\"ops-1\",\"displayName\":\"Ops\",\"role\":\"catalog\"}"));
        // The operator table is on the first shard only; the action runs, and is audited, on the second.
        ok(post("/api/v1/control/partners/" + moving.id() + "/suspend").with(controlUser("ops-1"))
                .contentType("application/json").content("{\"reason\":\"check\"}"));
        ok(post("/api/v1/control/partners/" + moving.id() + "/restore").with(controlUser("ops-1"))
                .contentType("application/json").content("{\"reason\":\"done\"}"));
        read("/api/v1/control/me", controlUser("ops-1"));

        // ---- cities: a new salon follows its city, a city without a route belongs nowhere ----
        Salon later = salon("Late", "almaty", "biz-late");
        assertThat(count(second, "partner", later.id())).isOne();
        assertThat(count(first, "partner", later.id())).isZero();
        mvc.perform(partnerCreate("Nowhere", "shymkent", "biz-nowhere")).andExpect(status().isServiceUnavailable());
        mvc.perform(get("/api/v1/public/salons?city=shymkent")).andExpect(status().isServiceUnavailable());
        registerCity("shymkent");
        assertThat(second.queryForObject("SELECT state FROM route_fence WHERE city_id = ?", String.class,
                CityIds.of("shymkent"))).isEqualTo("MOVED");

        // ---- the second shard stops answering ----
        second.execute("ALTER ROLE " + RoutedCluster.RUNTIME_USER + " NOLOGIN");
        second.queryForList("SELECT pg_terminate_backend(pid) FROM pg_stat_activity WHERE usename = ?",
                RoutedCluster.RUNTIME_USER);
        Thread.sleep(700); // past the window in which the pool hands out a connection without checking it
        try {
            mvc.perform(get("/api/v1/consumer/appointments/" + newInMoving).with(as(consumer, "consumer")))
                    .andExpect(status().isServiceUnavailable());
            mvc.perform(get("/api/v1/consumer/appointments").with(as(consumer, "consumer")))
                    .andExpect(status().isServiceUnavailable());
            mvc.perform(booking(consumer, staying, "18:00", key())).andExpect(status().isServiceUnavailable());
            mvc.perform(get("/api/v1/control/summary").with(controlUser())).andExpect(status().isServiceUnavailable());
            read("/api/v1/partner/appointments", staying.biz(), "business");
            read("/api/v1/public/salons?city=astana", consumer, "consumer");
            worker.cycle();
        } finally {
            second.execute("ALTER ROLE " + RoutedCluster.RUNTIME_USER + " LOGIN");
        }
        Thread.sleep(5500); // the pool's cool-down of the failed shard

        ok(post("/api/v1/consumer/appointments/" + inStaying + "/cancel").with(as(consumer, "consumer")));
        ok(post("/api/v1/consumer/appointments/" + newInMoving + "/cancel").with(as(consumer, "consumer")));

        // ---- reverse ----
        assertThat(migrator().reverse(moved.migrationId(), TablePlan.load(CLUSTER.owner, "beauty")).reached())
                .isEqualTo(CityMigrator.Step.SWITCHED);
        publish();
        assertThat(ids(read("/api/v1/consumer/appointments", consumer, "consumer")))
                .containsExactlyInAnyOrder(inMoving, inStaying, newInMoving, newInStaying);
        assertThat(read("/api/v1/consumer/appointments/" + newInMoving, consumer, "consumer").get("status").asString())
                .isEqualTo("cancelled");
        assertThat(read("/api/v1/partner/appointments", moving.biz(), "business").size()).isEqualTo(3);
        assertThat(read("/api/v1/partner/me", later.biz(), "business").get("id").asString()).isEqualTo(later.id());
        assertThat(control("/api/v1/control/partners").get("total").asInt()).isEqualTo(3);
        assertThat(control("/api/v1/control/appointments").get("total").asInt()).isEqualTo(5);
        assertThat(read("/api/v1/consumer/favorites/salons", consumer, "consumer").size()).isOne();
        read("/api/v1/pro/me", "pro-1", "pro");
        // 15:00, not later: this master stops at 18:00 on Mondays and Tuesdays, and day() falls on any weekday.
        String back = created(booking(consumer, moving, "15:00", key())).get("id").asString();
        assertThat(count(first, "appointment_request", back)).isOne();
        assertThat(count(second, "appointment_request", back)).isZero();
    }

    // ---- helpers ----

    private CityMigrator migrator() {
        return new CityMigrator(CLUSTER.platform, connector, step -> { });
    }

    private static void publish() throws InterruptedException {
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        Thread.sleep(400);
    }

    private void registerCity(String slug) {
        var platform = new JdbcTemplate(CLUSTER.platform);
        platform.update("INSERT INTO city (id, region_id, slug, name) SELECT ?, id, ?, ? FROM region LIMIT 1",
                CityIds.of(slug), slug, slug);
        new RouteAdmin(CLUSTER.platform, connector).assignRoute("beauty", CityIds.of(slug),
                platform.queryForObject("SELECT id FROM logical_shard WHERE code = 'beauty-1-l1'", UUID.class));
    }

    private Salon salon(String name, String city, String biz) throws Exception {
        String id = created(partnerCreate(name, city, biz)).get("id").asString();
        StringBuilder days = new StringBuilder();
        for (int weekday = 1; weekday <= 7; weekday++) {
            days.append(weekday > 1 ? "," : "")
                    .append("{\"weekday\":" + weekday + ",\"startTime\":\"09:00:00\",\"endTime\":\"20:00:00\"}");
        }
        ok(put("/api/v1/partner/schedule").with(as(biz, "business")).contentType("application/json")
                .content("{\"days\":[" + days + "]}"));
        String specialist = created(post("/api/v1/partner/specialists").with(as(biz, "business"))
                .contentType("application/json").content("{\"name\":\"Master\"}")).get("id").asString();
        String service = created(post("/api/v1/partner/services").with(as(biz, "business"))
                .contentType("application/json").content("{\"categoryId\":\"" + BARBER + "\",\"titleRu\":\"Cut\","
                        + "\"priceType\":\"fixed\",\"priceFromTenge\":5000,\"durationMinutes\":30,\"bufferMinutes\":0,"
                        + "\"active\":true}")).get("id").asString();
        return new Salon(id, biz, service, specialist, city);
    }

    private MockHttpServletRequestBuilder partnerCreate(String name, String city, String biz) {
        return post("/api/v1/control/partners").with(controlUser()).contentType("application/json")
                .content("{\"name\":\"" + name + "\",\"city\":\"" + city + "\",\"addressText\":\"Abay 1\","
                        + "\"memberSubject\":\"" + biz + "\"}");
    }

    private MockHttpServletRequestBuilder booking(String consumer, Salon salon, String time, String key) {
        return post("/api/v1/consumer/appointments").with(as(consumer, "consumer")).header("Idempotency-Key", key)
                .contentType("application/json")
                .content("{\"serviceId\":\"" + salon.service() + "\",\"slotStart\":\"" + slot(time) + "\"}");
    }

    private MockHttpServletRequestBuilder accept(String subject, String code) {
        return post("/api/v1/pro/invite/accept").with(as(subject, "pro")).contentType("application/json")
                .content("{\"code\":\"" + code + "\"}");
    }

    private static UUID installation(String subject) {
        return UUID.nameUUIDFromBytes(subject.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    private void device(String subject, String role, String app) throws Exception {
        ok(put("/api/v1/notifications/devices").with(app(subject, role, app)).contentType("application/json")
                .content("{\"installationId\":\"" + installation(subject) + "\",\"app\":\"" + app + "\","
                        + "\"platform\":\"android\",\"locale\":\"ru\",\"token\":\"token-" + installation(subject)
                        + "\"}"));
    }

    private static String day() {
        return LocalDate.now(ZONE).plusDays(2).toString();
    }

    private static String slot(String time) {
        return ZonedDateTime.of(LocalDate.parse(day()), LocalTime.parse(time), ZONE).toOffsetDateTime().toString();
    }

    private static String key() {
        return "key-" + UUID.randomUUID();
    }

    private static int count(JdbcTemplate db, String table, String id) {
        return db.queryForObject("SELECT count(*) FROM " + table + " WHERE id = ?", Integer.class, UUID.fromString(id));
    }

    private static List<String> ids(JsonNode list) {
        List<String> ids = new ArrayList<>();
        list.forEach(node -> ids.add(node.get("id").asString()));
        return ids;
    }

    private JsonNode ok(MockHttpServletRequestBuilder request) throws Exception {
        var response = mvc.perform(request).andExpect(status().is2xxSuccessful()).andReturn().getResponse();
        String body = response.getContentAsString();
        return body.isEmpty() ? null : JSON.readTree(body);
    }

    private JsonNode created(MockHttpServletRequestBuilder request) throws Exception {
        return ok(request);
    }

    private JsonNode read(String path, String subject, String role) throws Exception {
        return ok(get(path).with(as(subject, role)));
    }

    private JsonNode read(String path, JwtRequestPostProcessor as) throws Exception {
        return ok(get(path).with(as));
    }

    private JsonNode control(String path) throws Exception {
        return read(path, controlUser());
    }

    private static JwtRequestPostProcessor controlUser() {
        return controlUser("ctl-1");
    }

    private static JwtRequestPostProcessor controlUser(String subject) {
        return jwt().jwt(j -> j.subject(subject).audience(List.of("zangar-api", "zangar-control-api")))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private static JwtRequestPostProcessor app(String subject, String role, String app) {
        return jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-" + app))
                .authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }

    private static JwtRequestPostProcessor as(String subject, String role) {
        return jwt().jwt(j -> j.subject(subject)).authorities(new SimpleGrantedAuthority("ROLE_" + role));
    }
}
