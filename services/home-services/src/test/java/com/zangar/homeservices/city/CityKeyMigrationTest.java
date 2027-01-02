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
 * Upgrade of a seeded V86 database through V89 (city_id) and V91 (owner decision for unprovable old orders), with a non-superuser migration role and a DML-only runtime role.
 * Ordered: the tests build on each other.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class CityKeyMigrationTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");
    /** UUID v3 of "zangar:city:almaty"; the same value every domain derives. */
    static final String ALMATY = java.util.UUID.nameUUIDFromBytes(
            "zangar:city:almaty".getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();

    /**
     * Old orders. 31: point outside the service's city; 32 and 34: no point and the service edited by Control afterwards
     * (34 is an Astana service); 33: edited, but the point confirms Almaty; 35: an untouched Astana service; 36: the same
     * service with a point just outside its box, so the unchanged service still proves Astana.
     */
    static final String OLD_ORDERS = """
            INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, master_name)
            SELECT ('00000001-0000-0000-0000-0000000000' || v.id)::uuid, '00000001-0000-0000-0000-000000000001', v.city, 't', 's', 1000, 'm'
            FROM (VALUES ('22', 'almaty'), ('23', 'astana'), ('24', 'astana')) v(id, city);
            INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status,
                    idempotency_key, slot_minutes, latitude, longitude, created_at)
            SELECT ('00000001-0000-0000-0000-0000000000' || v.id)::uuid, ('00000001-0000-0000-0000-0000000000' || v.offer)::uuid,
                   '00000001-0000-0000-0000-000000000001', 'old-' || v.id, now() + v.d * interval '1 hour', 's', '1',
                   'completed', 'idem-old-' || v.id, 60, v.lat, v.lon, now() - interval '1 day'
            FROM (VALUES ('31', '02', 1, 51.1::float8, 71.4::float8), ('32', '22', 2, NULL, NULL), ('33', '22', 3, 43.25, 76.9),
                         ('34', '23', 4, NULL, NULL), ('35', '24', 5, NULL, NULL), ('36', '24', 6, 50.93, 71.35))
                 v(id, offer, d, lat, lon);
            INSERT INTO control_configuration_event (actor_subject, action, resource_id)
            VALUES ('op', 'service.update', '00000001-0000-0000-0000-000000000022'),
                   ('op', 'service.update', '00000001-0000-0000-0000-000000000023');
            INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status)
            VALUES ('00000001-0000-0000-0000-000000000034', 'business', 'b', 'confirm', 'confirmed');
            INSERT INTO dispute (id, booking_id, consumer_subject, reason, description)
            VALUES ('00000001-0000-0000-0000-000000000051', '00000001-0000-0000-0000-000000000034', 'old-34', 'other', 'd');
            INSERT INTO dispute_message (id, dispute_id, author_role, author_subject, body)
            VALUES (gen_random_uuid(), '00000001-0000-0000-0000-000000000051', 'consumer', 'old-34', 'hello');
            INSERT INTO payment_intent (id, order_id, consumer_subject, provider, amount_tenge, status)
            VALUES ('00000001-0000-0000-0000-000000000081', '00000001-0000-0000-0000-000000000034', 'old-34', 'mock', 100, 'created');
            INSERT INTO payment_event (id, intent_id, type)
            VALUES (gen_random_uuid(), '00000001-0000-0000-0000-000000000081', 'created');
            -- A specialist of a company that never chose a city: not an order, so the decision does not cover it.
            INSERT INTO partner (id, name) VALUES ('00000001-0000-0000-0000-000000000041', 'no city');
            INSERT INTO specialist (id, partner_id, name) VALUES ('00000001-0000-0000-0000-000000000042', '00000001-0000-0000-0000-000000000041', 'x');
            """;
    static final String ASTANA = java.util.UUID.nameUUIDFromBytes(
            "zangar:city:astana".getBytes(java.nio.charset.StandardCharsets.UTF_8)).toString();
    /** A child and its parent disagree. Orders are excluded: they keep the city they were made in. */
    static final String MISMATCHES = "SELECT coalesce(sum(differs), 0) FROM city_key_report() WHERE table_name <> 'booking_request'";

    static final String DETERMINED = "SELECT string_agg(id::text || city_id::text, ',' ORDER BY id) FROM booking_request "
            + "WHERE id::text NOT SIMILAR TO '00000001-%(31|32|34)'";
    static String determined;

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
        migrator(OLD_ORDERS);
        flyway("89");
        assertThat(text("SELECT string_agg(right(id::text, 2), ',' ORDER BY id) FROM booking_request WHERE city_id IS NULL"))
                .isEqualTo("31,32,34,36");
        determined = text(DETERMINED);
        flyway("91");
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    @Test @Order(1)
    void unprovableOldOrdersAndTheirRowsAreAlmatyAndProvenOnesAreUnchanged() throws Exception {
        // Left without a city: nothing that belongs to an order.
        assertThat(report("without_city")).isEqualTo(Map.of("order_photo", 1L, "specialist", 1L,
                "specialist_connection_request", 1L, "realtime_event", realtimeWithoutCity()));
        assertThat(number("SELECT count(*) FROM realtime_event WHERE booking_id IS NOT NULL AND city_id IS NULL")).isZero();
        for (String id : List.of("31", "32", "33", "34")) {
            assertThat(orderCity("00000001-0000-0000-0000-0000000000" + id)).as(id).isEqualTo(ALMATY);
        }
        assertThat(orderCity("00000001-0000-0000-0000-000000000035")).isEqualTo(ASTANA);
        assertThat(orderCity("00000001-0000-0000-0000-000000000036")).isEqualTo(ASTANA);
        // Nothing determined before V91 changed; 36 joins them, resolved by its unchanged service.
        assertThat(text(DETERMINED)).isEqualTo(determined + ",00000001-0000-0000-0000-000000000036" + ASTANA);
        for (String rows : List.of("booking_event WHERE booking_id::text LIKE '%34'", "dispute WHERE id::text LIKE '00000001-%51'",
                "dispute_message WHERE dispute_id::text LIKE '00000001-%51'", "payment_intent WHERE id::text LIKE '00000001-%81'",
                "payment_event WHERE intent_id::text LIKE '00000001-%81'")) {
            assertThat(text("SELECT string_agg(DISTINCT city_id::text, ',') FROM " + rows)).as(rows).isEqualTo(ALMATY);
        }
        assertThat(number(MISMATCHES)).isZero();
        // The one order that differs from its service is the Astana service's order assigned by the decision.
        assertThat(report("differs")).isEqualTo(Map.of("booking_request", 1L));
    }

    @Test @Order(2)
    void previousReleaseWritesAsRuntimeRoleGetTheirCity() throws Exception {
        // The grants file always describes the newest schema, and a deployment applies it after every migration.
        flyway("latest");
        migrator(script("runtime-grants.sql"));
        // Newer than the seed, which is also written into the old schema: one row so that the report covers it.
        migrator("INSERT INTO specialist_time_off (id, specialist_id, starts_on, ends_on) "
                + "SELECT gen_random_uuid(), id, '2030-01-01', '2030-01-02' FROM specialist LIMIT 1");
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
        assertThat(number("SELECT count(*) FROM realtime_event WHERE booking_id IS NOT NULL AND city_id IS NULL")).isZero();
        assertThat(orderCity("00000002-0000-0000-0000-000000000004")).isEqualTo(ALMATY);
        assertThat(number(MISMATCHES)).isZero();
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
        assertThat(orderCity("00000002-0000-0000-0000-000000000004")).isEqualTo(ALMATY);
        assertThat(number(MISMATCHES)).isZero();
    }

    /** As the runtime role: the city of a new order is the city of its service, including after the service moved. */
    @Test @Order(4)
    void newOrdersTakeTheCityOfTheirService() throws Exception {
        try (var c = app(); var s = c.createStatement()) {
            s.execute(newOrder("61", "00000001-0000-0000-0000-000000000024"));
            s.execute(newOrder("62", "00000002-0000-0000-0000-000000000002"));
            s.execute(newOrder("63", "00000001-0000-0000-0000-000000000002"));
            s.execute("INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status) "
                    + "VALUES ('00000003-0000-0000-0000-000000000061', 'business', 'b', 'confirm', 'confirmed')");
        }
        assertThat(orderCity("00000003-0000-0000-0000-000000000061")).isEqualTo(ASTANA);
        assertThat(orderCity("00000003-0000-0000-0000-000000000062")).isEqualTo(ASTANA);
        assertThat(orderCity("00000003-0000-0000-0000-000000000063")).isEqualTo(ALMATY);
        assertThat(text("SELECT city_id::text FROM booking_event WHERE booking_id::text LIKE '00000003-%61'")).isEqualTo(ASTANA);
        assertThat(number(MISMATCHES)).isZero();
    }

    @Test @Order(5)
    void backfillIsOwnerOnlyAndRepeatableAndGuardsStayOn() throws Exception {
        assertThatThrownBy(() -> {
            try (var c = app(); var s = c.createStatement()) {
                s.execute("SELECT city_key_backfill()");
            }
        }).isInstanceOfSatisfying(SQLException.class, e -> assertThat(e.getSQLState()).isEqualTo("42501"));
        assertThat(number("SELECT city_key_backfill()")).isZero();
        // Append-only guards are on again after the backfill.
        assertThatThrownBy(() -> migrator("UPDATE payment_event SET type = 'x'")).hasMessageContaining("append-only");
    }

    static String newOrder(String id, String offer) {
        return "INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status, "
                + "idempotency_key, slot_minutes) SELECT '00000003-0000-0000-0000-0000000000" + id + "', id, partner_id, 'new-"
                + id + "', now() + interval '" + id + " hours', 's', '1', 'pending', 'idem-new-" + id + "', 60 "
                + "FROM service_offer WHERE id = '" + offer + "'";
    }

    static String orderCity(String id) throws SQLException {
        return text("SELECT city_id::text FROM booking_request WHERE id = '" + id + "'");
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
