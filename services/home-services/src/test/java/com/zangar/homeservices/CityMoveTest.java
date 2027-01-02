package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.admin.ShardConnector;
import com.zangar.dbrouting.rebalance.CityMigrator;
import com.zangar.dbrouting.rebalance.CityMoveCli;
import com.zangar.dbrouting.rebalance.TablePlan;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.routing.RoutedExecutor;
import java.time.Duration;
import java.time.Instant;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import java.util.function.Consumer;
import javax.sql.DataSource;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.springframework.test.annotation.DirtiesContext;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

/**
 * Stage 7 on the real home schema: one city moves to a second PostgreSQL server while the service keeps running,
 * survives orchestrator crashes, and moves back with what was written on the new shard.
 */
@SpringBootTest(properties = "zangar.control.bootstrap-super-admins=ctl")
@AutoConfigureMockMvc
@DirtiesContext
class CityMoveTest {
    static final RoutedCluster CLUSTER = new RoutedCluster("almaty", "astana");
    static final RoutedCluster.SecondShard SECOND = CLUSTER.addSecondShard();

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        r.add("DB_URL", () -> "jdbc:postgresql://127.0.0.1:1/unused");
        r.add("DB_USER", () -> "unused");
        r.add("DB_PASSWORD", () -> "unused");
        r.add("zangar.routing.enabled", () -> "true");
        r.add("zangar.routing.shard", () -> "home-1");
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

    private final JdbcTemplate first = CLUSTER.sql;
    private final JdbcTemplate second = new JdbcTemplate(SECOND.owner());
    private final JdbcTemplate platform = new JdbcTemplate(CLUSTER.platform);
    private final UUID almaty = CityIds.of("almaty");
    private final UUID astana = CityIds.of("astana");
    private final ShardConnector connector =
            shard -> shard.code().equals("home-2") ? SECOND.owner() : CLUSTER.owner;
    private int hour;

    private record Offer(String service, String consumer) { }

    private CityMigrator migrator(Consumer<CityMigrator.Step> listener) {
        return new CityMigrator(CLUSTER.platform, connector, listener);
    }

    private static Consumer<CityMigrator.Step> crashAt(CityMigrator.Step at) {
        return step -> {
            if (step == at) {
                throw new AssertionError("crash at " + at);
            }
        };
    }

    @Test
    void aCityMovesSurvivesCrashesAndComesBack() throws Exception {
        Offer moving = offer("almaty");
        Offer staying = offer("astana");
        book(moving).andExpect(status().isCreated());
        book(moving).andExpect(status().isCreated());
        book(staying).andExpect(status().isCreated());
        UUID order = first.queryForObject("SELECT id FROM booking_request WHERE city_id = ? LIMIT 1", UUID.class,
                almaty);
        satellites(first, order, "one");
        satellites(first, first.queryForObject("SELECT id FROM booking_request WHERE city_id = ?", UUID.class,
                astana), "other");

        TablePlan plan = TablePlan.load(CLUSTER.owner, "home");
        var request = new CityMigrator.Request(plan, almaty, SECOND.logicalShard(), false, false);

        CityMoveCli cli = new CityMoveCli(environment()::get);
        assertThat(cli.run(List.of("plan", "home", "almaty", "home-2-l1"))).contains("PREFLIGHT", "booking_request=2");

        // Crash after the preflight; writes go on, the city is not fenced yet.
        assertThatThrownBy(() -> migrator(crashAt(CityMigrator.Step.PREFLIGHT)).migrate(request))
                .isInstanceOf(AssertionError.class);
        UUID id = platform.queryForObject("SELECT id FROM shard_migration WHERE status = 'COPYING'", UUID.class);
        book(moving).andExpect(status().isCreated());

        // Crash after the initial copy; what is written now has to arrive with the final sync.
        assertThatThrownBy(() -> migrator(crashAt(CityMigrator.Step.INITIAL_COPY)).resume(id, plan))
                .isInstanceOf(AssertionError.class);
        book(moving).andExpect(status().isCreated());
        first.update("UPDATE order_stage SET title = 'changed' WHERE city_id = ?", almaty);
        first.update("DELETE FROM order_chat_message WHERE city_id = ? AND body = 'one'", almaty);

        // Crash with the city fenced: it takes no writes, from the service or from anyone else; astana works.
        assertThatThrownBy(() -> migrator(crashAt(CityMigrator.Step.FENCED)).resume(id, plan))
                .isInstanceOf(AssertionError.class);
        int before = count(first, "booking_request", almaty);
        book(moving).andExpect(status().isServiceUnavailable());
        assertRejected(first, "UPDATE booking_request SET street = 'x' WHERE city_id = ?", almaty);
        assertRejected(first, "DELETE FROM order_stage WHERE city_id = ?", almaty);
        book(staying).andExpect(status().isCreated());
        first.update("UPDATE order_stage SET title = 'astana writes' WHERE city_id = ?", astana);
        assertThat(count(first, "booking_request", almaty)).isEqualTo(before);

        for (CityMigrator.Step step : List.of(CityMigrator.Step.FINAL_SYNC, CityMigrator.Step.VERIFIED,
                CityMigrator.Step.SWITCHED)) {
            assertThatThrownBy(() -> migrator(crashAt(step)).resume(id, plan)).isInstanceOf(AssertionError.class);
        }
        assertThat(migrator(s -> { }).resume(id, plan).reached()).isEqualTo(CityMigrator.Step.SWITCHED);

        sameCity(plan, first, second);
        for (TablePlan.Table table : plan.tables()) {
            assertThat(cityIds(second, table.name()))
                    .as("nothing of other cities in %s", table.name()).doesNotContain(astana);
        }
        assertThat(count(second, "booking_request", almaty)).isEqualTo(before);
        assertThat(second.queryForObject("SELECT count(*) FROM thread_photo", Integer.class)).isOne();

        // The old shard refuses the city for good; the service on it keeps serving the other city.
        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        Thread.sleep(400);
        assertRejected(first, "UPDATE booking_request SET street = 'x' WHERE city_id = ?", almaty);
        assertRejected(second, "INSERT INTO geo_district (id, city_slug, name_ru, name_kk, name_en) "
                + "VALUES (gen_random_uuid(), 'astana', ?, 'd', 'd')", "d");
        book(moving).andExpect(status().isServiceUnavailable());
        book(staying).andExpect(status().isCreated());

        // Writes on the new shard, with the runtime role: ids must not collide with what the old shard issues.
        JdbcTemplate app = new JdbcTemplate(new DriverManagerDataSource(SECOND.server().getJdbcUrl(),
                RoutedCluster.RUNTIME_USER, RoutedCluster.RUNTIME_PASSWORD));
        UUID fresh = UUID.randomUUID();
        app.update("INSERT INTO booking_request SELECT (jsonb_populate_record(b, jsonb_build_object("
                + "'id', ?::uuid, 'idempotency_key', 'moved-' || ?, 'slot_start', b.slot_start + interval '9 days', "
                + "'order_number', 'Z-' || nextval('order_number_seq')))).* FROM booking_request b WHERE b.id = ?",
                fresh.toString(), fresh.toString(), order);
        satellites(app, fresh, "after the switch");
        second.update("DELETE FROM order_stage WHERE booking_id = ?", order);
        assertThat(second.queryForObject("SELECT city_id FROM booking_request WHERE id = ?", UUID.class, fresh))
                .isEqualTo(almaty);
        assertThat(second.queryForObject("SELECT max(seq) FROM order_chat_message", Long.class)).isGreaterThan(
                first.queryForObject("SELECT max(seq) FROM order_chat_message", Long.class));
        book(staying).andExpect(status().isCreated());

        assertThat(migrator(s -> { }).reverse(id, plan).reached()).isEqualTo(CityMigrator.Step.SWITCHED);
        sameCity(plan, second, first);
        assertThat(count(first, "booking_request", almaty)).isEqualTo(before + 1);
        assertThat(first.queryForObject("SELECT count(*) FROM order_stage WHERE booking_id = ?", Integer.class, order))
                .as("deleted on the new shard, deleted after coming back").isZero();
        assertRejected(second, "UPDATE booking_request SET street = 'x' WHERE city_id = ?", almaty);
        assertThatThrownBy(() -> migrator(s -> { }).reverse(id, plan)).isInstanceOf(RoutingException.class)
                .hasMessageContaining("moved again");

        CLUSTER.export(Instant.now().plus(Duration.ofHours(1)));
        Thread.sleep(400);
        book(moving).andExpect(status().isCreated());
        book(staying).andExpect(status().isCreated());
        List<String> numbers = new ArrayList<>(first.queryForList("SELECT order_number FROM booking_request",
                String.class));
        assertThat(numbers).doesNotHaveDuplicates();
        List<Long> sequences = first.queryForList("SELECT seq FROM order_chat_message", Long.class);
        assertThat(sequences).doesNotHaveDuplicates();
        satellites(first, first.queryForObject("SELECT id FROM booking_request WHERE city_id = ? "
                + "ORDER BY created_at DESC LIMIT 1", UUID.class, almaty), "home again");

        // The operator command moves it again, over the copy the second shard kept.
        assertThatThrownBy(() -> cli.run(List.of("migrate", "home", "almaty", "home-2-l1")))
                .hasMessageContaining("already has rows");
        String output = cli.run(List.of("refresh", "home", "almaty", "home-2-l1"));
        assertThat(output).contains("SWITCHED").doesNotContain("jdbc:", "PASSWORD");
        sameCity(plan, first, second);
        UUID latest = platform.queryForObject("SELECT id FROM shard_migration WHERE status = 'SWITCHED' "
                + "ORDER BY finished_at DESC LIMIT 1", UUID.class);
        assertThat(cli.run(List.of("resume", "home", latest.toString()))).contains("SWITCHED");
        assertThat(cli.run(List.of("reverse", "home", latest.toString()))).contains("SWITCHED");
        sameCity(plan, second, first);
    }

    private static Map<String, String> environment() {
        return Map.of("PLATFORM_DB_URL", CLUSTER.platformServer.getJdbcUrl(),
                "PLATFORM_DB_USER", CLUSTER.platformServer.getUsername(),
                "PLATFORM_DB_PASSWORD", CLUSTER.platformServer.getPassword(),
                "SHARD_HOME_1_ADMIN_USER", CLUSTER.shardServer.getUsername(),
                "SHARD_HOME_1_ADMIN_PASSWORD", CLUSTER.shardServer.getPassword(),
                "SHARD_HOME_2_ADMIN_USER", SECOND.server().getUsername(),
                "SHARD_HOME_2_ADMIN_PASSWORD", SECOND.server().getPassword());
    }

    @Test
    void theCatalogClassifiesEveryTableAndGuardsEveryCityTable() {
        assertThat(first.queryForList("SELECT c.relname FROM pg_class c WHERE c.relnamespace = 'public'::regnamespace "
                + "AND c.relkind IN ('r', 'p') AND NOT c.relispartition AND c.relname NOT LIKE 'flyway%' "
                + "EXCEPT SELECT table_name FROM city_move_catalog()", String.class)).isEmpty();
        // The two security tables only note which city something concerned: Control's records, not city data. The two
        // outboxes carry the city of an event of this shard that is waiting to be sent.
        assertThat(first.queryForList("SELECT table_name FROM information_schema.columns WHERE "
                + "table_schema = 'public' AND column_name = 'city_id' AND table_name NOT IN ('event_outbox', "
                + "'global_outbox', 'route_fence', 'security_event', 'security_incident') AND table_name IN (SELECT table_name FROM city_move_catalog() "
                + "WHERE placement <> 'city')", String.class)).isEmpty();
    }

    /** Rows that hang off an order in several ways: sequences, derived city, partitioned and child tables. */
    private static void satellites(JdbcTemplate db, UUID order, String text) {
        UUID specialist = db.queryForObject("SELECT s.id FROM specialist s JOIN booking_request b "
                + "ON b.partner_id = s.partner_id WHERE b.id = ? LIMIT 1", UUID.class, order);
        db.update("INSERT INTO order_chat_message (id, client_message_id, booking_id, specialist_id, author_role, "
                + "author_subject, body) VALUES (gen_random_uuid(), gen_random_uuid(), ?, ?, 'consumer', 'c', ?)",
                order, specialist, text);
        db.update("INSERT INTO order_stage (id, booking_id, position, title, created_by_role) VALUES "
                + "(gen_random_uuid(), ?, 1, ?, 'pro')", order, text);
        UUID dispute = UUID.randomUUID();
        db.update("INSERT INTO dispute (id, booking_id, consumer_subject, reason, description) VALUES "
                + "(?, ?, 'c', 'other', ?)", dispute, order, text);
        db.update("INSERT INTO dispute_message (id, dispute_id, author_role, author_subject, body) VALUES "
                + "(gen_random_uuid(), ?, 'consumer', 'c', ?)", dispute, text);
        if (!"after the switch".equals(text) && !"home again".equals(text) && !"other".equals(text)) {
            db.update("INSERT INTO thread_photo (id, owner_subject, dispute_id, content_type, size_bytes, "
                    + "storage_key) VALUES (gen_random_uuid(), 'c', ?, 'image/png', 10, ?)", dispute,
                    UUID.randomUUID().toString());
        }
    }

    private static void assertRejected(JdbcTemplate db, String sql, Object parameter) {
        assertThatThrownBy(() -> db.update(sql, parameter)).satisfies(e ->
                assertThat(RoutedExecutor.fenceRejected((RuntimeException) e)).as(e.getMessage()).isTrue());
    }

    private static Set<UUID> cityIds(JdbcTemplate db, String table) {
        return table.equals("thread_photo") ? Set.of()
                : new HashSet<>(db.queryForList("SELECT DISTINCT city_id FROM " + table + " WHERE city_id IS NOT NULL",
                        UUID.class));
    }

    private void sameCity(TablePlan plan, JdbcTemplate source, JdbcTemplate target) {
        for (TablePlan.Table table : plan.tables()) {
            String query = "SELECT t::text FROM " + table.name() + " t WHERE " + table.cityPredicate();
            assertThat(utc(target, query)).as(table.name()).containsExactlyInAnyOrderElementsOf(utc(source, query));
        }
    }

    private List<String> utc(JdbcTemplate db, String query) {
        DataSource dataSource = db.getDataSource();
        try (var connection = dataSource.getConnection(); var zone = connection.createStatement()) {
            zone.execute("SET TimeZone = 'UTC'");
            try (var statement = connection.prepareStatement(query)) {
                statement.setObject(1, almaty);
                List<String> rows = new ArrayList<>();
                try (var result = statement.executeQuery()) {
                    while (result.next()) {
                        rows.add(result.getString(1));
                    }
                }
                return rows;
            }
        } catch (java.sql.SQLException e) {
            throw new IllegalStateException(e);
        }
    }

    private static int count(JdbcTemplate db, String table, UUID city) {
        return db.queryForObject("SELECT count(*) FROM " + table + " WHERE city_id = ?", Integer.class, city);
    }

    private Offer offer(String city) throws Exception {
        String biz = "biz-" + UUID.randomUUID();
        mvc.perform(post("/api/v1/control/partners").with(BookingApiTest.control()).contentType("application/json")
                .content("{\"name\":\"M " + biz + "\",\"memberSubject\":\"" + biz + "\"}")).andExpect(status().isCreated());
        // Its specialists belong to the company's city, which has to be the city it serves for that city to move.
        first.update("UPDATE partner SET city = ? WHERE id = (SELECT partner_id FROM partner_member WHERE subject = ?)",
                city, biz);
        mvc.perform(post("/api/v1/partner/specialists").with(BookingApiTest.as(biz, "business")).contentType("application/json")
                .content("{\"name\":\"Master\"}")).andExpect(status().isCreated());
        String body = mvc.perform(post("/api/v1/partner/services").with(BookingApiTest.as(biz, "business"))
                        .contentType("application/json").content("{\"city\":\"" + city + "\",\"title\":\"Tap\","
                                + "\"summary\":\"Swap\",\"categoryId\":\"3f1c0001-0000-4000-8000-000000000001\",\"priceFrom\":6000,\"masterName\":\"Almat\",\"workStart\":\"09:00\","
                                + "\"workEnd\":\"21:00\",\"slotMinutes\":60}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return new Offer(BookingApiTest.JSON.readTree(body).get("id").asString(), "c-" + UUID.randomUUID());
    }

    private ResultActions book(Offer offer) throws Exception {
        int slot = hour++;
        return mvc.perform(post("/api/v1/booking-requests").with(BookingApiTest.as(offer.consumer(), "consumer"))
                .header("Idempotency-Key", "key-" + UUID.randomUUID()).contentType("application/json")
                .content("{\"serviceId\":\"" + offer.service() + "\",\"slot\":\""
                        + BookingApiTest.slot(3 + slot / 10, 9 + slot % 10) + "\",\"street\":\"Abay 1\","
                        + "\"apartment\":\"1\"}"));
    }
}
