package com.zangar.homeservices.partitions;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.homeservices.partitions.infrastructure.PartitionMaintenance;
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
import org.junit.jupiter.api.condition.DisabledIfEnvironmentVariable;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.jdbc.datasource.DriverManagerDataSource;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * Upgrade of a V85 database with data to the partitioned schema, run like on DEV: a non-superuser migration role and a
 * DML-only runtime role. Ordered: later tests change the partition layout.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
// Needs a disposable cluster of its own (roles, an empty database): skipped when the tests run against an external one.
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class PartitioningTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");
    static final List<String> TABLES = List.of("booking_event", "control_audit_log", "mkt_campaign_event", "realtime_event");
    static final String BOOKING = "00000000-0000-0000-0000-0000000000b1";
    static final String CAMPAIGN = "00000000-0000-0000-0000-0000000000c1";
    static final YearMonth NOW = YearMonth.now(ZoneOffset.UTC);
    static Map<String, String> before;
    static String structureBefore;
    static long maxEventBefore;

    @BeforeAll
    static void upgradeFromV85() throws Exception {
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
        flyway("85");
        // The grants as the previous release had them: no partition functions, newer marketing, security, global channel, privacy or time-off tables yet.
        migrator(script("runtime-grants.sql").lines().filter(l -> !l.contains("partition_") && !l.matches(NEWER_MARKETING_TABLES)
                && !l.matches(".*(security_|risk_|fraud_|_restriction|verification_|legal_|account_data_|global_|specialist_time_off).*")).collect(Collectors.joining("\n")));
        seed();
        before = snapshot();
        structureBefore = structure();
        maxEventBefore = number("SELECT max(id) FROM booking_event");
        flyway("latest");
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    /** Grant lines of the marketing tables added by V93 to V95 and V104. */
    static final String NEWER_MARKETING_TABLES =
            ".*mkt_(budget|ad_spend|spend|emergency|partner_|competitor|market_|automation|followup|content_|ai_agent_|audience_|provider_|deep_link).*";

    static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), "svc_migrator", "mig").target(target)
                // Flyway's default lock would make V88's CREATE INDEX CONCURRENTLY wait for Flyway itself.
                .configuration(Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
    }

    static void seed() throws Exception {
        migrator("""
                INSERT INTO partner (id, name) VALUES ('00000000-0000-0000-0000-0000000000a1', 'p');
                INSERT INTO service_offer (id, partner_id, city, title, summary, price_from, master_name)
                VALUES ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000a1', 'almaty', 't', 's', 1000, 'm');
                INSERT INTO booking_request (id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status,
                                             idempotency_key, slot_minutes)
                VALUES ('%1$s', '00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000a1', 'client-1',
                        now() + interval '1 day', 'street', '1', 'pending', 'idem-key-0001', 60);
                INSERT INTO notification_device (id, subject, app, installation_id, token, locale)
                VALUES (gen_random_uuid(), 'client-1', 'client', gen_random_uuid(), 'token-0123456789-0123456789', 'ru');
                INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status, created_at)
                SELECT '%1$s', 'business', 'b', 'confirm', 'confirmed', now() - make_interval(months => m) FROM generate_series(0, 14) m;
                INSERT INTO notification_seen (subject, app, event_id) SELECT 'client-1', 'client', min(id) FROM booking_event;
                INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id, created_at)
                SELECT 'a', 'super_admin', 'operator.invited', 'operator', 'x', now() - make_interval(months => m) FROM generate_series(0, 14) m;
                INSERT INTO mkt_campaign (id, name, objective, channel, created_by) VALUES ('%2$s', 'n', 'awareness', 'push', 'a');
                INSERT INTO mkt_campaign_event (campaign_id, actor_subject, action, created_at)
                SELECT '%2$s', 'a', 'create', now() - make_interval(months => m) FROM generate_series(0, 14) m;
                """.formatted(BOOKING, CAMPAIGN));
    }

    /** Full content of every converted table. */
    static Map<String, String> snapshot() throws Exception {
        var out = new java.util.TreeMap<String, String>();
        for (String t : TABLES) {
            out.put(t, text("SELECT count(*) || ':' || coalesce(md5(string_agg((to_jsonb(x) - 'city_id')::text, ',' ORDER BY x.id)), '') FROM " + t + " x"));
        }
        return out;
    }

    /** Columns, CHECK and foreign keys, indexes (besides the primary key), owner and runtime grants of the four tables. */
    static String structure() throws Exception {
        String in = "('booking_event','control_audit_log','mkt_campaign_event','realtime_event')";
        return text("SELECT string_agg(line, E'\\n' ORDER BY line) FROM ("
                + "SELECT c.relname || ' column ' || a.attnum || ' ' || a.attname || ' ' || format_type(a.atttypid, a.atttypmod) || ' ' || a.attnotnull"
                + " || ' ' || coalesce(pg_get_expr(d.adbin, d.adrelid), '') AS line FROM pg_class c JOIN pg_attribute a ON a.attrelid = c.oid AND a.attnum > 0 AND NOT a.attisdropped AND a.attname <> 'city_id'"
                + " LEFT JOIN pg_attrdef d ON d.adrelid = c.oid AND d.adnum = a.attnum WHERE a.attname <> 'city_id' AND c.relname IN " + in
                + " UNION ALL SELECT c.relname || ' constraint ' || k.conname || ' ' || pg_get_constraintdef(k.oid) FROM pg_constraint k"
                + " JOIN pg_class c ON c.oid = k.conrelid WHERE c.relname IN " + in + " AND k.contype IN ('c', 'f')"
                // Extended after the conversion, by V96.
                + " AND k.conname <> 'control_audit_log_target_type_check'"
                + " UNION ALL SELECT replace(indexdef, ' ON ONLY ', ' ON ') FROM pg_indexes WHERE tablename IN " + in + " AND indexname NOT LIKE '%pkey'"
                // Added after the conversion, by V88.
                + " AND indexname NOT IN ('idx_booking_event_auto_decline', 'idx_booking_event_created')"
                + " UNION ALL SELECT c.relname || ' owner ' || pg_get_userbyid(c.relowner) FROM pg_class c WHERE c.relname IN " + in
                + " UNION ALL SELECT c.relname || ' grant ' || a.grantee::regrole || ' ' || a.privilege_type FROM pg_class c, aclexplode(c.relacl) a"
                + " WHERE c.relname IN " + in + ") s");
    }

    @Test @Order(1)
    void upgradeKeepsEveryRowStructureAndSequence() throws Exception {
        assertThat(snapshot()).isEqualTo(before);
        assertThat(structure()).isEqualTo(structureBefore);
        for (String t : TABLES) {
            assertThat(text("SELECT relkind::text FROM pg_class WHERE relname = '" + t + "'")).isEqualTo("p");
            assertThat(number("SELECT count(*) FROM " + t + "_default")).isZero();
            // The id sequence now belongs to the parent.
            assertThat(text("SELECT pg_get_serial_sequence('" + t + "', 'id')")).isEqualTo("public." + t + "_id_seq");
        }
        assertThat(number("SELECT count(*) FROM booking_event_history")).isEqualTo(15);
    }

    /** The previous release with the grants it already had, right after the migration and before grants are re-applied. */
    @Test @Order(2)
    void previousReleaseStatementsKeepWorking() throws Exception {
        try (var c = app(); var s = c.createStatement()) {
            long id = number(s, "INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status) VALUES ('"
                    + BOOKING + "', 'business', 'b', 'assign', 'assigned') RETURNING id");
            assertThat(id).isEqualTo(maxEventBefore + 1);
            s.execute("INSERT INTO notification_seen (subject, app, event_id) VALUES ('client-1', 'client', " + id + ")");
            s.execute("INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id) VALUES ('a', 'x', 'operator.invited', 'operator', 'y')");
            s.execute("INSERT INTO mkt_campaign_event (campaign_id, actor_subject, action) VALUES ('" + CAMPAIGN + "', 'a', 'pause')");
            s.execute("DELETE FROM realtime_event WHERE created_at < now() - interval '30 days'");
            // Both AFTER INSERT triggers still recognise the table although a partition received the row.
            assertThat(number("SELECT count(*) FROM notification_outbox WHERE event_key = 'booking_event:" + id + "' AND action = 'assign'")).isOne();
            assertThat(number("SELECT count(*) FROM realtime_event WHERE booking_id = '" + BOOKING + "' AND topic = 'order' AND action = 'assign'")).isOne();
        }
    }

    @Test @Order(3)
    void shippedGrantsPassTheShippedCheckAndRuntimeStaysWithoutDdl() throws Exception {
        migrator(script("runtime-grants.sql"));
        migrator(script("runtime-grants.sql"));
        String check = java.nio.file.Files.readString(java.nio.file.Path.of("ops/check-runtime-grants.sql"))
                .replace(":'runtime_role'", "'svc_app'").replace("\\gset", ";");
        migrator(check);
        try (var c = app(); var s = c.createStatement()) {
            for (String sql : List.of("CREATE TABLE booking_event_y2099m01 PARTITION OF booking_event FOR VALUES FROM ('2099-01-01') TO ('2099-02-01')",
                    "ALTER TABLE booking_event DETACH PARTITION booking_event_history", "DROP TABLE realtime_event_default",
                    "SELECT * FROM booking_event_history", "DELETE FROM realtime_event_history",
                    "UPDATE booking_event SET action = 'x'", "DELETE FROM booking_event", "TRUNCATE control_audit_log",
                    "SELECT partition_ensure_months('booking_request', 3)", "SELECT partition_drop_expired('booking_event', 12)",
                    "SELECT partition_drop_expired('control_audit_log', 12)", "SELECT partition_bounds('booking_event')")) {
                assertThatThrownBy(() -> s.execute(sql)).as(sql).isInstanceOfSatisfying(SQLException.class,
                        e -> assertThat(e.getSQLState()).isEqualTo("42501"));
            }
            assertThatThrownBy(() -> s.execute("SELECT partition_ensure_months('booking_event', 37)")).hasMessageContaining("between 0 and 36");
        }
    }

    @Test @Order(4)
    void constraintsAndAuditImmutabilityHoldOnParentAndPartitions() throws Exception {
        assertSqlState("23514", "INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status) VALUES ('" + BOOKING + "', 'nobody', 'b', 'a', 's')");
        assertSqlState("23503", "INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status) VALUES (gen_random_uuid(), 'pro', 'b', 'a', 's')");
        assertSqlState("23503", "INSERT INTO mkt_campaign_event (campaign_id, actor_subject, action) VALUES (gen_random_uuid(), 'a', 'x')");
        migrator("INSERT INTO control_audit_log (actor_subject, actor_role, action, target_type, target_id, created_at) VALUES ('a', 'x', 'operator.invited', 'operator', 'z', now() + interval '1 month')");
        String next = "control_audit_log" + suffix(NOW.plusMonths(1));
        for (String table : List.of("control_audit_log", "control_audit_log_history", next)) {
            for (String sql : List.of("UPDATE " + table + " SET reason = 'x'", "DELETE FROM " + table, "TRUNCATE " + table)) {
                assertThatThrownBy(() -> migrator(sql)).as(sql).hasMessageContaining("append-only");
            }
        }
        assertThatThrownBy(() -> migrator("TRUNCATE control_audit_log_default")).hasMessageContaining("append-only");
    }

    @Test @Order(5)
    void notificationSeenStaysReferentiallyIntact() throws Exception {
        long seen = number("SELECT min(event_id) FROM notification_seen");
        long unseen = number("SELECT max(id) FROM booking_event WHERE id NOT IN (SELECT event_id FROM notification_seen)");
        try (var c = app(); var s = c.createStatement()) {
            assertThatThrownBy(() -> s.execute("INSERT INTO notification_seen (subject, app, event_id) VALUES ('s', 'client', 999999)"))
                    .isInstanceOfSatisfying(SQLException.class, e -> assertThat(e.getSQLState()).isEqualTo("23503"))
                    .hasMessageContaining("999999");
            s.execute("INSERT INTO notification_seen (subject, app, event_id) VALUES ('client-1', 'client', " + seen + ") ON CONFLICT DO NOTHING");
        }
        assertSqlState("23503", "DELETE FROM booking_event WHERE id = " + seen);
        assertSqlState("23503", "UPDATE booking_event SET id = 888888 WHERE id = " + seen);
        for (String table : List.of("booking_event", "booking_event_history", "booking_event_default",
                "booking_event" + suffix(NOW.plusMonths(1)))) {
            assertSqlState("23503", "TRUNCATE " + table);
        }
        // Moving a seen event to another partition keeps its id and is not a deletion.
        migrator("UPDATE booking_event SET created_at = now() + interval '2 months' WHERE id = " + seen);
        migrator("DELETE FROM booking_event WHERE id = " + unseen);
    }

    @Test @Order(6)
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

    @Test @Order(7)
    void maintenanceCreatesFuturePartitionsIdempotentlyAndReportsMetrics() throws Exception {
        var meters = new SimpleMeterRegistry();
        var maintenance = new PartitionMaintenance(JdbcClient.create(new DriverManagerDataSource(PG.getJdbcUrl(), "svc_app", "app")), meters, 5, 0);
        maintenance.maintain();
        long partitions = number("SELECT count(*) FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid WHERE c.relkind = 'r'");
        maintenance.maintain();
        assertThat(number("SELECT count(*) FROM pg_inherits i JOIN pg_class c ON c.oid = i.inhrelid WHERE c.relkind = 'r'")).isEqualTo(partitions);
        for (String t : TABLES) {
            assertThat(meters.get("zangar.partitions.months.ahead").tag("table", t).gauge().value()).isEqualTo(5);
            assertThat(meters.get("zangar.partitions.default.rows").tag("table", t).gauge().value()).isZero();
            assertThat(number("SELECT count(*) FROM pg_class WHERE relname = '" + t + suffix(NOW.plusMonths(5)) + "'")).isOne();
        }
        assertThat(meters.find("zangar.partitions.failures").counters()).hasSize(3)
                .allSatisfy(counter -> assertThat(counter.count()).isZero());
        // Triggers are inherited by partitions created at run time.
        migrator("INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status, created_at) VALUES ('"
                + BOOKING + "', 'business', 'b', 'reschedule', 'confirmed', now() + interval '5 months')");
        assertThat(number("SELECT count(*) FROM notification_outbox WHERE action = 'reschedule'")).isOne();
        assertSqlState("23503", "TRUNCATE booking_event" + suffix(NOW.plusMonths(5)));
        assertThatThrownBy(() -> migrator("TRUNCATE control_audit_log" + suffix(NOW.plusMonths(5)))).hasMessageContaining("append-only");
    }

    @Test @Order(8)
    void concurrentMaintenanceCreatesEachMonthOnce() throws Exception {
        int threads = 8;
        var start = new CountDownLatch(1);
        try (var pool = Executors.newFixedThreadPool(threads)) {
            var results = new ArrayList<java.util.concurrent.Future<Long>>();
            for (int i = 0; i < threads; i++) {
                results.add(pool.submit(() -> {
                    try (var c = app(); var s = c.createStatement()) {
                        start.await();
                        return number(s, "SELECT partition_ensure_months('booking_event', 9)");
                    }
                }));
            }
            start.countDown();
            long created = 0;
            for (var r : results) created += r.get();
            assertThat(created).isEqualTo(4); // months 6..9
        }
    }

    @Test @Order(9)
    void defaultPartitionCatchesRowsAndTheDocumentedRunbookDrainsIt() throws Exception {
        YearMonth far = NOW.plusMonths(11);
        String partition = "booking_event" + suffix(far);
        migrator("INSERT INTO booking_event (booking_id, actor_role, actor_subject, action, to_status, created_at) VALUES ('"
                + BOOKING + "', 'business', 'b', 'problem_reported', 'confirmed', '" + far.atDay(10) + " 00:00:00+00')");
        var meters = new SimpleMeterRegistry();
        var maintenance = new PartitionMaintenance(JdbcClient.create(new DriverManagerDataSource(PG.getJdbcUrl(), "svc_app", "app")), meters, 12, 0);
        maintenance.maintain();
        assertThat(meters.get("zangar.partitions.default.rows").tag("table", "booking_event").gauge().value()).isOne();
        assertThat(meters.get("zangar.partitions.months.ahead").tag("table", "booking_event").gauge().value()).isEqualTo(10);
        long outbox = number("SELECT count(*) FROM notification_outbox");
        long rows = number("SELECT count(*) FROM booking_event");

        String doc = java.nio.file.Files.readString(java.nio.file.Path.of("../../docs/database/PARTITIONING.md"));
        String runbook = doc.substring(doc.indexOf("```sql\n-- runbook") + 7, doc.indexOf("```", doc.indexOf("```sql\n-- runbook") + 7));
        migrator(runbook.replace("booking_event_yYYYYmMM", partition));

        assertThat(number("SELECT count(*) FROM booking_event_default")).isZero();
        assertThat(number("SELECT count(*) FROM " + partition)).isOne();
        assertThat(number("SELECT count(*) FROM booking_event")).isEqualTo(rows);
        assertThat(number("SELECT count(*) FROM notification_outbox")).isEqualTo(outbox);
        assertThat(number("SELECT count(*) FROM pg_trigger WHERE tgrelid = 'booking_event_default'::regclass AND tgname = 'push_booking' AND tgenabled = 'O'")).isOne();
    }

    @Test @Order(10)
    void retentionDropsOnlyExpiredRealtimePartitions() throws Exception {
        var jdbc = JdbcClient.create(new DriverManagerDataSource(PG.getJdbcUrl(), "svc_app", "app"));
        var meters = new SimpleMeterRegistry();
        // Retention off (default): nothing is dropped. A fresh database has nothing older than the history partition,
        // so an old month is staged by hand.
        migrator("ALTER TABLE realtime_event DETACH PARTITION realtime_event_history");
        migrator("CREATE TABLE realtime_event_old PARTITION OF realtime_event FOR VALUES FROM ('" + NOW.minusMonths(20).atDay(1)
                + "') TO ('" + NOW.minusMonths(19).atDay(1) + "')");
        new PartitionMaintenance(jdbc, meters, 3, 0).maintain();
        assertThat(number("SELECT count(*) FROM pg_class WHERE relname = 'realtime_event_old'")).isOne();
        long partitions = number("SELECT count(*) FROM pg_inherits");
        new PartitionMaintenance(jdbc, meters, 3, 12).maintain();
        assertThat(number("SELECT count(*) FROM pg_class WHERE relname = 'realtime_event_old'")).isZero();
        assertThat(number("SELECT count(*) FROM pg_inherits")).isLessThan(partitions);
        assertThat(number("SELECT count(*) FROM pg_class WHERE relname = 'booking_event_history'")).isOne();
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
