package com.zangar.beauty.partitions;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.beauty.partitions.infrastructure.PartitionMaintenance;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.time.YearMonth;
import java.time.ZoneOffset;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.stream.Collectors;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.MethodOrderer;
import org.junit.jupiter.api.Order;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.TestMethodOrder;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * Upgrade of a V12 database with data to the partitioned schema, run like on DEV: a non-superuser migration role and a
 * DML-only runtime role. Ordered: later tests change the partition layout.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
class PartitioningTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");
    static final List<String> TABLES = List.of("appointment_event", "control_audit_log");
    static final String APPOINTMENT = "00000000-0000-0000-0000-0000000000b1";
    static final YearMonth NOW = YearMonth.now(ZoneOffset.UTC);
    static Map<String, String> before;
    static long maxEventBefore;

    @BeforeAll
    static void upgradeFromV12() throws Exception {
        PG.start();
        try (var c = admin(); var s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("CREATE ROLE svc_app LOGIN NOINHERIT PASSWORD 'app'");
            s.execute("ALTER DATABASE " + PG.getDatabaseName() + " OWNER TO svc_migrator");
            s.execute("REVOKE ALL ON SCHEMA public FROM PUBLIC");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
            s.execute("REVOKE ALL ON DATABASE " + PG.getDatabaseName() + " FROM PUBLIC");
            s.execute("GRANT CONNECT ON DATABASE " + PG.getDatabaseName() + " TO svc_app");
        }
        flyway("12");
        // The grants as the previous release had them: no partition functions yet.
        migrator(script("runtime-grants.sql").lines().filter(l -> !l.contains("partition_")).collect(Collectors.joining("\n")));
        migrator("""
                INSERT INTO partner (id, name, city) VALUES ('00000000-0000-0000-0000-0000000000a1', 'p', 'almaty');
                INSERT INTO service_offer (id, partner_id, city, title_ru, price_type, price_from_tenge, duration_minutes)
                VALUES ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000a1', 'almaty', 't', 'fixed', 1000, 60);
                INSERT INTO appointment_request (id, service_id, partner_id, consumer_subject, service_title_ru, partner_name, city,
                        price_type, price_from_tenge, currency, duration_minutes, slot_start, slot_end, status, idempotency_key)
                VALUES ('%1$s', '00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000a1', 'client-1', 't', 'p',
                        'almaty', 'fixed', 1000, 'KZT', 60, now() + interval '1 day', now() + interval '25 hours', 'pending', 'idem-key-0001');
                INSERT INTO notification_device (id, subject, app, installation_id, token, locale)
                VALUES (gen_random_uuid(), 'client-1', 'client', gen_random_uuid(), 'token-0123456789-0123456789', 'ru');
                INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, to_status, created_at)
                SELECT '%1$s', 'business', 'b', 'confirm', 'confirmed', now() - make_interval(months => m) FROM generate_series(0, 14) m;
                INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id, created_at)
                SELECT 'a', 'super_admin', 'operator.invited', 'operator', 'x', now() - make_interval(months => m) FROM generate_series(0, 14) m;
                """.formatted(APPOINTMENT));
        before = snapshot();
        maxEventBefore = number("SELECT max(id) FROM appointment_event");
        flyway("latest");
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), "svc_migrator", "mig").target(target).load().migrate();
    }

    /** Content, CHECK/foreign keys, indexes (besides the primary key), owner and runtime grants of the converted tables. */
    static Map<String, String> snapshot() throws Exception {
        var out = new java.util.TreeMap<String, String>();
        for (String t : TABLES) {
            out.put(t + " rows", text("SELECT count(*) || ':' || md5(string_agg((to_jsonb(x) - 'city_id')::text, ',' ORDER BY x.id)) FROM " + t + " x"));
            out.put(t + " constraints", text("SELECT coalesce(string_agg(conname || ' ' || pg_get_constraintdef(oid), ';' ORDER BY conname), '') "
                    + "FROM pg_constraint WHERE conrelid = '" + t + "'::regclass AND contype IN ('c', 'f')"));
            out.put(t + " indexes", text("SELECT coalesce(string_agg(replace(indexdef, ' ON ONLY ', ' ON '), ';' ORDER BY indexname), '') "
                    + "FROM pg_indexes WHERE tablename = '" + t + "' AND indexname NOT LIKE '%pkey'"));
            out.put(t + " access", text("SELECT pg_get_userbyid(relowner) || (SELECT string_agg(a.grantee::regrole || a.privilege_type, ',' "
                    + "ORDER BY a.grantee::regrole::text, a.privilege_type) FROM aclexplode(relacl) a) FROM pg_class WHERE oid = '" + t + "'::regclass"));
        }
        return out;
    }

    @Test @Order(1)
    void upgradeKeepsRowsStructureGrantsAndSequence() throws Exception {
        var expected = new java.util.TreeMap<>(before);
        // V42, later than the conversion, lets the audit log name a client.
        expected.computeIfPresent("control_audit_log constraints",
                (k, v) -> v.replace("'review'::text]", "'review'::text, 'client'::text]"));
        assertThat(snapshot()).isEqualTo(expected);
        for (String t : TABLES) {
            assertThat(text("SELECT relkind::text FROM pg_class WHERE relname = '" + t + "'")).isEqualTo("p");
            assertThat(number("SELECT count(*) FROM " + t + "_history")).isEqualTo(15);
            assertThat(number("SELECT count(*) FROM " + t + "_default")).isZero();
            assertThat(text("SELECT pg_get_serial_sequence('" + t + "', 'id')")).isEqualTo("public." + t + "_id_seq");
        }
    }

    @Test @Order(2)
    void previousReleaseStatementsKeepWorkingAndPushStillFires() throws Exception {
        try (var c = app(); var s = c.createStatement()) {
            long id = number(s, "INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, to_status) VALUES ('"
                    + APPOINTMENT + "', 'business', 'b', 'assign', 'assigned') RETURNING id");
            assertThat(id).isEqualTo(maxEventBefore + 1);
            assertThat(number("SELECT count(*) FROM notification_outbox WHERE event_key = 'appointment_event:" + id + "'")).isOne();
            s.execute("INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id) VALUES ('a', 'x', 'operator.invited', 'operator', 'y')");
        }
    }

    @Test @Order(3)
    void shippedGrantsPassTheShippedCheckAndRuntimeStaysWithoutDdl() throws Exception {
        migrator(script("runtime-grants.sql"));
        migrator(script("check-runtime-grants.sql").replace(":'runtime_role'", "'svc_app'").replace("\\gset", ";"));
        assertThat(number("SELECT count(*) FROM pg_depend d JOIN pg_class seq ON seq.oid = d.objid AND seq.relkind = 'S' "
                + "WHERE d.deptype = 'a' AND has_table_privilege('svc_app', d.refobjid, 'INSERT') "
                + "AND CASE WHEN seq.relkind = 'S' THEN NOT has_sequence_privilege('svc_app', seq.oid, 'USAGE') ELSE false END"))
                .as("serial columns of insertable tables without sequence USAGE").isZero();
        try (var c = app(); var s = c.createStatement()) {
            for (String sql : List.of("ALTER TABLE appointment_event DETACH PARTITION appointment_event_history",
                    "DROP TABLE control_audit_log_default", "SELECT * FROM appointment_event_history",
                    "DELETE FROM appointment_event", "TRUNCATE control_audit_log",
                    "SELECT partition_ensure_months('appointment_request', 3)", "SELECT partition_bounds('appointment_event')")) {
                assertThatThrownBy(() -> s.execute(sql)).as(sql).isInstanceOfSatisfying(SQLException.class,
                        e -> assertThat(e.getSQLState()).isEqualTo("42501"));
            }
        }
    }

    @Test @Order(4)
    void constraintsAndAuditImmutabilityHoldOnPartitions() throws Exception {
        assertSqlState("23503", "INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, to_status) VALUES (gen_random_uuid(), 'pro', 'b', 'a', 's')");
        migrator("INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id, created_at) VALUES ('a', 'x', 'operator.invited', 'operator', 'z', now() + interval '1 month')");
        for (String table : List.of("control_audit_log", "control_audit_log_history", "control_audit_log" + suffix(NOW.plusMonths(1)))) {
            for (String sql : List.of("UPDATE " + table + " SET reason = 'x'", "DELETE FROM " + table, "TRUNCATE " + table)) {
                assertThatThrownBy(() -> migrator(sql)).as(sql).hasMessageContaining("append-only");
            }
        }
        assertThatThrownBy(() -> migrator("TRUNCATE control_audit_log_default")).hasMessageContaining("append-only");
    }

    @Test @Order(5)
    void monthFiltersPruneToOnePartition() throws Exception {
        for (String t : TABLES) {
            var plan = new StringBuilder();
            try (var c = app(); var s = c.createStatement(); var rs = s.executeQuery("EXPLAIN SELECT * FROM " + t
                    + " WHERE created_at >= '" + NOW.plusMonths(2).atDay(1) + " 00:00:00+00' AND created_at < '"
                    + NOW.plusMonths(3).atDay(1) + " 00:00:00+00'")) {
                while (rs.next()) plan.append(rs.getString(1)).append('\n');
            }
            assertThat(plan.toString()).contains(t + suffix(NOW.plusMonths(2)))
                    .doesNotContain(t + "_history", t + "_default", t + suffix(NOW.plusMonths(1)), t + suffix(NOW.plusMonths(3)));
        }
    }

    @Test @Order(6)
    void maintenanceCreatesFuturePartitionsIdempotentlyConcurrentlyAndReportsMetrics() throws Exception {
        var meters = new SimpleMeterRegistry();
        var jdbc = JdbcClient.create(new DriverManagerDataSource(PG.getJdbcUrl(), "svc_app", "app"));
        var start = new CountDownLatch(1);
        try (var pool = Executors.newFixedThreadPool(6)) {
            var results = new ArrayList<java.util.concurrent.Future<?>>();
            for (int i = 0; i < 6; i++) {
                results.add(pool.submit(() -> {
                    start.await();
                    new PartitionMaintenance(jdbc, meters, 6).maintain();
                    return null;
                }));
            }
            start.countDown();
            for (var r : results) r.get();
        }
        new PartitionMaintenance(jdbc, meters, 6).maintain();
        assertThat(meters.find("zangar.partitions.failures").counters()).hasSize(2)
                .allSatisfy(counter -> assertThat(counter.count()).isZero());
        for (String t : TABLES) {
            assertThat(number("SELECT count(*) FROM pg_inherits WHERE inhparent = '" + t + "'::regclass")).isEqualTo(8); // history, default, 6
            assertThat(text("SELECT months_ahead::text FROM partition_status() WHERE parent = '" + t + "'")).isEqualTo("6");
        }
    }

    @Test @Order(7)
    void defaultPartitionCatchesUncoveredRowsWithoutBlockingOtherMonths() throws Exception {
        var far = NOW.plusMonths(9);
        migrator("INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, to_status, created_at) VALUES ('"
                + APPOINTMENT + "', 'business', 'b', 'confirm', 'confirmed', '" + far.atDay(10) + " 00:00:00+00')");
        var meters = new SimpleMeterRegistry();
        new PartitionMaintenance(JdbcClient.create(new DriverManagerDataSource(PG.getJdbcUrl(), "svc_app", "app")), meters, 10).maintain();
        assertThat(number("SELECT count(*) FROM appointment_event_default")).isOne();
        assertThat(number("SELECT count(*) FROM pg_class WHERE relname = 'appointment_event" + suffix(NOW.plusMonths(10)) + "'")).isOne();
        assertThat(number("SELECT count(*) FROM pg_class WHERE relname = 'appointment_event" + suffix(far) + "'")).isZero();
    }

    static String suffix(YearMonth month) {
        return "_y%04dm%02d".formatted(month.getYear(), month.getMonthValue());
    }

    static String script(String name) throws Exception {
        try (var in = PartitioningTest.class.getResourceAsStream("/ops/" + name)) {
            return new String(in.readAllBytes()).replace(":runtime_role", "svc_app");
        }
    }

    static Connection admin() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword());
    }

    static Connection app() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_app", "app");
    }

    /** One transaction, as the owner of the schema. */
    static void migrator(String sql) throws SQLException {
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), "svc_migrator", "mig"); var s = c.createStatement()) {
            c.setAutoCommit(false);
            s.execute(sql);
            c.commit();
        }
    }

    static void assertSqlState(String state, String sql) {
        assertThatThrownBy(() -> migrator(sql)).as(sql).isInstanceOfSatisfying(SQLException.class,
                e -> assertThat(e.getSQLState()).isEqualTo(state));
    }

    static long number(String sql) throws SQLException {
        return Long.parseLong(text(sql));
    }

    static long number(Statement s, String sql) throws SQLException {
        try (ResultSet rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getLong(1);
        }
    }

    static String text(String sql) throws SQLException {
        try (var c = admin(); var s = c.createStatement(); var rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getString(1);
        }
    }
}
