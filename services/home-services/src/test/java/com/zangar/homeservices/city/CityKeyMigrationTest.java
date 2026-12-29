package com.zangar.homeservices.city;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.List;
import java.util.Map;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestMethodOrder;
import org.junit.jupiter.api.condition.DisabledIfEnvironmentVariable;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * Upgrade of a seeded V86 database to V89 (city_id), with a non-superuser migration role and a DML-only runtime role.
 * Ordered: the tests build on each other.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class CityKeyMigrationTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");
    /** UUID v3 of "zangar:city:almaty"; the same value every domain derives. */
    static final String ALMATY = java.util.UUID.nameUUIDFromBytes(
            "zangar:city:almaty".getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();

    /** Three old orders: point outside the city, service edited by Control afterwards, edited but the point confirms it. */
    static final String AMBIGUOUS = """
            INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, master_name)
            VALUES ('00000001-0000-0000-0000-000000000022', '00000001-0000-0000-0000-000000000001', 'almaty', 't2', 's', 1000, 'm');
            INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status,
                    idempotency_key, slot_minutes, latitude, longitude, created_at)
            SELECT ('00000001-0000-0000-0000-0000000000' || v.id)::uuid, ('00000001-0000-0000-0000-0000000000' || v.offer)::uuid,
                   '00000001-0000-0000-0000-000000000001', 'old-' || v.id, now() + v.d * interval '1 hour', 's', '1',
                   'completed', 'idem-old-' || v.id, 60, v.lat, v.lon, now() - interval '1 day'
            FROM (VALUES ('31', '02', 1, 51.1::float8, 71.4::float8), ('32', '22', 2, NULL, NULL), ('33', '22', 3, 43.25, 76.9))
                 v(id, offer, d, lat, lon);
            INSERT INTO control_configuration_event (actor_subject, action, resource_id)
            VALUES ('op', 'service.update', '00000001-0000-0000-0000-000000000022');
            INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status)
            VALUES ('00000001-0000-0000-0000-000000000032', 'business', 'b', 'confirm', 'confirmed');
            -- A specialist of a company that never chose a city.
            INSERT INTO partner (id, name) VALUES ('00000001-0000-0000-0000-000000000041', 'no city');
            INSERT INTO specialist (id, partner_id, name) VALUES ('00000001-0000-0000-0000-000000000042', '00000001-0000-0000-0000-000000000041', 'x');
            """;

    @BeforeAll
    static void upgrade() throws Exception {
        PG.start();
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword()); var s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("CREATE ROLE svc_app LOGIN NOINHERIT PASSWORD 'app'");
            s.execute("ALTER DATABASE " + PG.getDatabaseName() + " OWNER TO svc_migrator");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
        }
        flyway("86");
        migrator(seed(1));
        migrator(AMBIGUOUS);
        flyway("89");
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    @Test @Order(1)
    void historyIsFilledAndOnlyUnknownCitiesStayEmpty() throws Exception {
        // Unattached photo: no order yet. Two old orders are ambiguous, and so is everything below them.
        // The specialist of the company without a city (and its auto-created connection request) cannot be derived.
        assertThat(report("without_city")).isEqualTo(Map.of("booking_request", 2L, "booking_event", 1L, "order_photo", 1L,
                "specialist", 1L, "specialist_connection_request", 1L, "realtime_event", realtimeWithoutCity()));
        assertThat(report("differs")).isEmpty();
        assertThat(text("SELECT string_agg(right(id::text, 2), ',' ORDER BY id) FROM booking_request WHERE city_id IS NULL"))
                .isEqualTo("31,32");
        assertThat(text("SELECT city_id::text FROM booking_request WHERE id::text LIKE '00000001-%33'")).isEqualTo(ALMATY);
    }

    @Test @Order(2)
    void previousReleaseWritesAsRuntimeRoleGetTheirCity() throws Exception {
        // The grants file always describes the newest schema, and a deployment applies it after every migration.
        flyway("latest");
        migrator(script("runtime-grants.sql"));
        var before = report("without_city");
        // Documents are written by identity intake, not by this service's runtime role: everything else runs as that role.
        String[] parts = seed(2).split("(?m)^(?=INSERT INTO specialist_document)|(?<=, 'identity'\\);\n)");
        assertThat(parts).hasSize(3);
        try (var c = app(); var s = c.createStatement()) {
            s.execute(parts[0]);
        }
        migrator(parts[1]);
        try (var c = app(); var s = c.createStatement()) {
            s.execute(parts[2]);
        }
        var after = report("without_city");
        assertThat(after.get("order_photo")).isEqualTo(before.get("order_photo") + 1);
        after.keySet().removeAll(List.of("order_photo", "realtime_event"));
        before.keySet().removeAll(List.of("order_photo", "realtime_event"));
        assertThat(after).isEqualTo(before);
        assertThat(number("SELECT count(*) FROM city_key_report() WHERE total = 0")).isZero();
        // Rows without an order (membership, availability and similar signals) have no city by design.
        assertThat(number("SELECT count(*) FROM realtime_event WHERE booking_id IS NOT NULL AND city_id IS NULL"
                + " AND booking_id::text NOT LIKE '00000001-%32'")).isZero();
    }

    @Test @Order(3)
    void currentRowsFollowTheirParentAndOrdersDoNot() throws Exception {
        migrator(script("runtime-grants.sql"));
        try (var c = app(); var s = c.createStatement()) {
            s.execute("UPDATE service_offer SET city = 'astana' WHERE id = '00000002-0000-0000-0000-000000000002'");
            s.execute("UPDATE partner SET city = 'astana' WHERE id = '00000002-0000-0000-0000-000000000001'");
        }
        String astana = text("SELECT id::text FROM city WHERE slug = 'astana'");
        for (String table : List.of("service_offer_attribute", "user_favorite", "home_collection_item", "specialist",
                "specialist_schedule", "payment_collector")) {
            assertThat(number("SELECT count(*) FROM " + table + " WHERE city_id = '" + astana + "'")).as(table).isOne();
        }
        assertThat(text("SELECT city_id::text FROM booking_request WHERE id = '00000002-0000-0000-0000-000000000004'"))
                .isEqualTo(ALMATY);
    }

    @Test @Order(4)
    void backfillIsOwnerOnlyRepeatableAndResolvesChildrenAfterAManualDecision() throws Exception {
        assertThatThrownBy(() -> {
            try (var c = app(); var s = c.createStatement()) {
                s.execute("SELECT city_key_backfill()");
            }
        }).isInstanceOfSatisfying(SQLException.class, e -> assertThat(e.getSQLState()).isEqualTo("42501"));
        assertThat(number("SELECT city_key_backfill()")).isZero();
        migrator("UPDATE booking_request SET city_id = city_id_of('almaty') WHERE id = '00000001-0000-0000-0000-000000000032'");
        assertThat(number("SELECT city_key_backfill()")).isPositive();
        assertThat(report("without_city")).doesNotContainKey("booking_event");
        // Append-only guards are on again after the backfill.
        assertThatThrownBy(() -> migrator("UPDATE payment_event SET type = 'x'")).hasMessageContaining("append-only");
    }

    static long realtimeWithoutCity() throws Exception {
        return number("SELECT count(*) FROM realtime_event WHERE city_id IS NULL");
    }

    /** Tables whose count in the given report column is not zero. */
    static Map<String, Long> report(String column) throws Exception {
        var out = new java.util.TreeMap<String, Long>();
        try (var c = migratorConnection(); var s = c.createStatement();
                var rs = s.executeQuery("SELECT table_name, " + column + " FROM city_key_report() WHERE " + column + " > 0")) {
            while (rs.next()) out.put(rs.getString(1), rs.getLong(2));
        }
        return out;
    }

    static String seed(int batch) throws Exception {
        try (var in = CityKeyMigrationTest.class.getResourceAsStream("/city-key/seed.sql")) {
            return new String(in.readAllBytes(), java.nio.charset.StandardCharsets.UTF_8).replace("${n}", String.valueOf(batch));
        }
    }

    static String script(String name) throws Exception {
        return java.nio.file.Files.readString(java.nio.file.Path.of("src/main/resources/ops/" + name)).replace(":runtime_role", "svc_app");
    }

    static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), "svc_migrator", "mig").target(target)
                // As in application.yml: V88 builds indexes concurrently and would wait for Flyway's own transactional lock.
                .configuration(java.util.Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
    }

    static Connection migratorConnection() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_migrator", "mig");
    }

    static Connection app() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_app", "app");
    }

    static void migrator(String sql) throws SQLException {
        try (var c = migratorConnection(); var s = c.createStatement()) {
            s.execute(sql);
        }
    }

    static String text(String sql) throws SQLException {
        try (var c = migratorConnection(); var s = c.createStatement(); var rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getString(1);
        }
    }

    static long number(String sql) throws SQLException {
        return Long.parseLong(text(sql));
    }
}
