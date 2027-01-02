package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.security.test.web.servlet.setup.SecurityMockMvcConfigurers.springSecurity;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.homeservices.account.application.AccountDeletionService;
import com.zangar.homeservices.shared.ReadCopySync;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.context.ConfigurableApplicationContext;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.test.web.servlet.setup.MockMvcBuilders;
import org.springframework.web.context.WebApplicationContext;
import tools.jackson.databind.JsonNode;

/**
 * Two instances over two PostgreSQL servers: one on the primary shard, one on the second. After a city moves, the
 * second instance serves it over HTTP, with the company and person data the primary instance keeps changing.
 */
@SpringBootTest(properties = {"zangar.control.bootstrap-super-admins=ctl", "zangar.routing.replication=PT1H"})
@AutoConfigureMockMvc
@DirtiesContext
class ReadCopyTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        instance("home-1").forEach(pair -> r.add(pair[0], () -> pair[1]));
    }

    private static List<String[]> instance(String shard) {
        return List.of(new String[] {"DB_URL", "jdbc:postgresql://127.0.0.1:1/unused"},
                new String[] {"DB_USER", "unused"}, new String[] {"DB_PASSWORD", "unused"},
                new String[] {"zangar.routing.enabled", "true"}, new String[] {"zangar.routing.shard", shard},
                new String[] {"zangar.routing.snapshot-file", CLUSTER.snapshot.toString()},
                new String[] {"zangar.routing.signing-key", RoutedCluster.SIGNING_KEY},
                new String[] {"zangar.routing.refresh", "PT0.2S"},
                new String[] {"TEST_SHARD_USER", RoutedCluster.RUNTIME_USER},
                new String[] {"TEST_SHARD_PASSWORD", RoutedCluster.RUNTIME_PASSWORD},
                new String[] {"spring.flyway.enabled", "false"}, new String[] {"OIDC_ISSUER", "https://issuer.test"},
                new String[] {"OIDC_AUDIENCE", "zangar-api"},
                new String[] {"OIDC_JWK_SET_URI", "http://localhost:9/jwks"});
    }

    @Autowired MockMvc mvc;
    @Autowired ReadCopySync sync;
    @Autowired AccountDeletionService accounts;

    private final JdbcTemplate first = CLUSTER.sql;
    private final JdbcTemplate second = new JdbcTemplate(SECOND.owner());
    private final ShardConnector connector =
            shard -> shard.code().equals("home-2") ? SECOND.owner() : CLUSTER.owner;
    private int hour;

    private record Offer(String service, String business, String consumer) { }

    @Test
    void theSecondShardServesAMovedCityWithCompanyDataOwnedByThePrimary() throws Exception {
        Offer moving = offer("almaty");
        Offer staying = offer("astana");
        String order = json(ok(mvc, book(moving))).get("id").asString();
        ok(mvc, book(staying));
        ok(mvc, profile(moving.consumer(), "Aigerim"));
        ok(mvc, device(moving.consumer(), "token-one-" + UUID.randomUUID()));

        TablePlan plan = TablePlan.load(CLUSTER.owner, "home");
        CityMigrator migrator = new CityMigrator(CLUSTER.platform, connector, step -> { });
        // A company serving both cities with the same specialists keeps either city from moving.
        String secondCity = "{\"city\":\"astana\",\"title\":\"Pipe\",\"summary\":\"Fix\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":7000,"
                        + "\"masterName\":\"Almat\",\"workStart\":\"09:00\",\"workEnd\":\"21:00\","
                        + "\"slotMinutes\":60}";
        String shared = json(ok(mvc, post("/api/v1/partner/services")
                .with(BookingApiTest.as(moving.business(), "business")).contentType("application/json")
                .content(secondCity))).get("id").asString();
        assertThatThrownBy(() -> migrator.migrate(new CityMigrator.Request(plan, CityIds.of("almaty"),
                SECOND.logicalShard(), true, false))).hasMessageContaining("cannot move");
        first.update("DELETE FROM service_offer WHERE id = ?", UUID.fromString(shared));
        CityMigrator.Result moved = migrator.migrate(new CityMigrator.Request(plan, CityIds.of("almaty"),
                SECOND.logicalShard(), false, false));
        second.execute("SELECT home_replica_become_copy()");
        first.execute("SELECT home_replica_register('home-2')");
        publish();
        drain();

        try (ConfigurableApplicationContext other = secondInstance()) {
            MockMvc there = MockMvcBuilders.webAppContextSetup((WebApplicationContext) other)
                    .apply(springSecurity()).build();

            // The moved city is used on the second shard by the client and the business.
            read(there, "/api/v1/booking-requests/" + order, moving.consumer(), "consumer");
            String fresh = json(ok(there, book(moving))).get("id").asString();
            ok(there, post("/api/v1/partner/booking-requests/" + fresh + "/confirm")
                    .with(BookingApiTest.as(moving.business(), "business")));
            assertThat(count(second, "booking_request", "id", UUID.fromString(fresh))).isOne();
            assertThat(count(first, "booking_request", "id", UUID.fromString(fresh))).isZero();
            assertThat(read(there, "/api/v1/me/profile", moving.consumer(), "consumer").toString())
                    .contains("Aigerim");

            // The same company may not open in a city of the other shard: one person, one booking calendar.
            mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(moving.business(), "business"))
                    .contentType("application/json").content(secondCity)).andExpect(status().isServiceUnavailable());

            // Company and person data change on the primary and reach the copy.
            ok(mvc, profile(moving.consumer(), "Dana"));
            first.update("UPDATE partner SET name = 'Renamed' WHERE id = (SELECT partner_id FROM partner_member "
                    + "WHERE subject = ?)", moving.business());
            ReflectionTestUtils.invokeMethod(sync, "sweep");
            assertThat(read(there, "/api/v1/me/profile", moving.consumer(), "consumer").toString()).contains("Dana");
            assertThat(second.queryForObject("SELECT count(*) FROM partner WHERE name = 'Renamed'", Integer.class))
                    .isOne();
            String rotated = "token-two-" + UUID.randomUUID();
            ok(mvc, device(moving.consumer(), rotated));
            drain();
            assertThat(second.queryForObject("SELECT token FROM notification_device WHERE subject = ?", String.class,
                    moving.consumer())).isEqualTo(rotated);
            ok(mvc, delete("/api/v1/notifications/devices?app=client&installationId="
                    + installation(moving.consumer())).with(client(moving.consumer())));
            drain();
            assertThat(count(second, "notification_device", "subject", moving.consumer())).isZero();

            // The copy refuses to change them, and nothing changes on either side.
            there.perform(profile(moving.consumer(), "Elsewhere")).andExpect(status().isServiceUnavailable());
            there.perform(device(moving.consumer(), "token-three-" + UUID.randomUUID()))
                    .andExpect(status().isServiceUnavailable());
            assertThat(second.queryForObject("SELECT display_name FROM user_profile WHERE subject = ?", String.class,
                    moving.consumer())).isEqualTo("Dana");
            JdbcTemplate runtime = new JdbcTemplate(new DriverManagerDataSource(SECOND.server().getJdbcUrl(),
                    RoutedCluster.RUNTIME_USER, RoutedCluster.RUNTIME_PASSWORD));
            assertThatThrownBy(() -> runtime.update("UPDATE partner SET name = 'x'"))
                    .hasStackTraceContaining("written on the primary shard only");
            JdbcTemplate primaryRuntime = new JdbcTemplate(new DriverManagerDataSource(
                    CLUSTER.shardServer.getJdbcUrl(), RoutedCluster.RUNTIME_USER, RoutedCluster.RUNTIME_PASSWORD));
            assertThatThrownBy(() -> primaryRuntime.execute(
                    "SELECT home_replica_apply('partner', '{}'::jsonb, NULL)"))
                    .hasStackTraceContaining("not a read copy");

            // Nor can an export be complete there or on the copy, so neither hands out a partial one.
            for (MockMvc instance : List.of(mvc, there)) {
                instance.perform(post("/api/v1/me/data-export").with(client(moving.consumer())))
                        .andExpect(status().isServiceUnavailable());
            }

            // Erasing an account cannot see or reach the second shard, so it waits.
            String leaving = "c-" + UUID.randomUUID();
            ok(mvc, profile(leaving, "Leaving"));
            ok(mvc, post("/api/v1/me/account-deletion").with(client(leaving))
                    .contentType("application/json").content("{\"confirm\":true}"));
            first.update("UPDATE account_deletion_request SET requested_at = requested_at - interval '60 days', "
                    + "scheduled_for = scheduled_for - interval '60 days' WHERE subject = ?", leaving);
            assertThat((Integer) ReflectionTestUtils.invokeMethod(accounts, "executeDue")).isZero();
            assertThat(count(first, "user_profile", "subject", leaving)).isOne();

            // ---- back ----
            migrator.reverse(moved.migrationId(), plan);
            publish();
            drain();
            assertThat(json(ok(mvc, get("/api/v1/booking-requests/" + fresh).with(client(moving.consumer()))))
                    .get("id").asString()).isEqualTo(fresh);
            assertThat(read(mvc, "/api/v1/me/profile", moving.consumer(), "consumer").toString()).contains("Dana");
            assertThat(first.queryForObject("SELECT count(*) FROM partner WHERE name = 'Renamed'", Integer.class))
                    .isOne();
            ok(mvc, book(moving));
            there.perform(book(moving)).andExpect(status().isServiceUnavailable());
        }
    }

    private ConfigurableApplicationContext secondInstance() {
        List<String> arguments = new ArrayList<>(instance("home-2").stream()
                .map(pair -> "--" + pair[0] + "=" + pair[1]).toList());
        arguments.add("--server.port=0");
        arguments.add("--zangar.routing.replication=PT1H");
        return new SpringApplicationBuilder(com.zangar.homeservices.Application.class)
                .run(arguments.toArray(String[]::new));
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
        ok(mvc, post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"M " + biz + "\",\"memberSubject\":\"" + biz + "\"}"));
        // Its specialists belong to the company's city, which has to be the city it serves for that city to move.
        first.update("UPDATE partner SET city = ? WHERE id = (SELECT partner_id FROM partner_member WHERE subject = ?)",
                city, biz);
        ok(mvc, post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business"))
                .contentType("application/json").content("{\"name\":\"Master\"}"));
        String service = json(ok(mvc, post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))
                .contentType("application/json").content("{\"city\":\"" + city + "\",\"title\":\"Tap\","
                        + "\"summary\":\"Swap\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":6000,\"masterName\":\"Almat\",\"workStart\":\"09:00\","
                        + "\"workEnd\":\"21:00\",\"slotMinutes\":60}"))).get("id").asString();
        return new Offer(service, biz, "c-" + UUID.randomUUID());
    }

    private MockHttpServletRequestBuilder book(Offer offer) {
        int slot = hour++;
        return post("/api/v1/booking-requests").with(BookingApiTest.as(offer.consumer(), "consumer"))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + offer.service() + "\",\"slot\":\""
                        + BookingApiTest.slot(3 + slot / 10, 9 + slot % 10) + "\",\"street\":\"Abay 1\","
                        + "\"apartment\":\"1\"}");
    }

    private static MockHttpServletRequestBuilder profile(String subject, String name) {
        return put("/api/v1/me/profile").with(client(subject)).contentType("application/json")
                .content("{\"displayName\":\"" + name + "\"}");
    }

    private static MockHttpServletRequestBuilder device(String subject, String token) {
        return put("/api/v1/notifications/devices").with(client(subject)).contentType("application/json")
                .content("{\"app\":\"client\",\"platform\":\"android\",\"installationId\":\"" + installation(subject)
                        + "\",\"locale\":\"ru\",\"token\":\"" + token + "\"}");
    }

    private static UUID installation(String subject) {
        return UUID.nameUUIDFromBytes(subject.getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    private static JwtRequestPostProcessor client(String subject) {
        return jwt().jwt(j -> j.subject(subject).claim("azp", "zangar-client"))
                .authorities(new SimpleGrantedAuthority("ROLE_consumer"));
    }

    private static String ok(MockMvc instance, MockHttpServletRequestBuilder request) throws Exception {
        var response = instance.perform(request).andReturn().getResponse();
        assertThat(response.getStatus()).as(response.getContentAsString()).isBetween(200, 299);
        return response.getContentAsString();
    }

    private static JsonNode json(String body) {
        return BookingApiTest.JSON.readTree(body);
    }

    private static JsonNode read(MockMvc instance, String path, String subject, String role) throws Exception {
        return json(ok(instance, get(path).with(BookingApiTest.as(subject, role))));
    }

    private static int count(JdbcTemplate db, String table, String column, Object value) {
        return db.queryForObject("SELECT count(*) FROM " + table + " WHERE " + column + " = ?", Integer.class, value);
    }
}
