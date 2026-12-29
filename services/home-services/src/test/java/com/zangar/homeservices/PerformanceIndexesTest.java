package com.zangar.homeservices;

import static org.assertj.core.api.Assertions.assertThat;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.condition.DisabledIfEnvironmentVariable;
import org.testcontainers.containers.PostgreSQLContainer;

/**
 * V88 on a database with data: the indexes of the high-severity findings are built (also after an interrupted run) and
 * the planner uses them instead of reading the whole table.
 */
// Migrates an empty database step by step, so it needs a cluster of its own.
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class PerformanceIndexesTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");

    @BeforeAll
    static void upgradeFromV86() throws SQLException {
        PG.start();
        flyway("86");
        try (var c = connect(); var s = c.createStatement()) {
            seed(s);
            // What an interrupted concurrent build leaves behind.
            s.execute("CREATE INDEX idx_booking_created ON booking_request (created_at DESC, id)");
            s.execute("UPDATE pg_index SET indisvalid = false WHERE indexrelid = 'idx_booking_created'::regclass");
        }
        flyway("latest");
        try (var c = connect(); var s = c.createStatement()) {
            s.execute("VACUUM ANALYZE");
        }
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    @Test
    void everyIndexIsValidIncludingEachPartition() throws SQLException {
        assertThat(rows("SELECT c.relname FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid WHERE NOT i.indisvalid")).isEmpty();
        assertThat(rows("SELECT relname FROM pg_class WHERE relname IN ('idx_payment_intent_order', 'idx_booking_created',"
                + " 'idx_booking_event_auto_decline', 'idx_booking_event_created')")).hasSize(4);
        String partitions = rows("SELECT count(*) FROM pg_inherits WHERE inhparent = 'booking_event'::regclass").getFirst();
        for (String index : List.of("idx_booking_event_auto_decline", "idx_booking_event_created")) {
            assertThat(rows("SELECT count(*) FROM pg_inherits WHERE inhparent = '" + index + "'::regclass")).containsExactly(partitions);
        }
    }

    @Test
    void aPartitionAddedLaterGetsTheIndexes() throws SQLException {
        rows("SELECT partition_ensure_months('booking_event', 5)");
        assertThat(rows("SELECT count(*) FROM pg_inherits WHERE inhparent = 'idx_booking_event_auto_decline'::regclass"))
                .isEqualTo(rows("SELECT count(*) FROM pg_inherits WHERE inhparent = 'booking_event'::regclass"));
    }

    @Test
    void theLatestPaymentOfAnOrderIsReadByIndex() throws SQLException {
        String plan = plan("SELECT b.id, (SELECT pi.id FROM payment_intent pi WHERE pi.order_id = b.id ORDER BY pi.created_at DESC LIMIT 1)"
                + " FROM booking_request b ORDER BY b.created_at DESC, b.id LIMIT 50");
        assertThat(plan).contains("idx_payment_intent_order").contains("idx_booking_created").doesNotContain("Seq Scan on payment_intent")
                .doesNotContain("Seq Scan on booking_request");
    }

    @Test
    void theAutoDeclineFlagIsReadByThePartialIndex() throws SQLException {
        String plan = plan("SELECT b.id, EXISTS (SELECT 1 FROM booking_event ev WHERE ev.booking_id = b.id AND ev.action = 'auto_decline')"
                + " FROM booking_request b WHERE b.consumer_subject = 'client-1' ORDER BY b.created_at DESC, b.id DESC LIMIT 20");
        assertThat(plan).contains("idx_booking_event_auto_decline").doesNotContain("Seq Scan on booking_event_history");
    }

    @Test
    void todaysEventsAreReadByTheirTime() throws SQLException {
        String plan = plan("SELECT count(*) FROM booking_event WHERE created_at >= now() - interval '1 hour' AND created_at < now()");
        assertThat(plan).contains("idx_booking_event_created").doesNotContain("Seq Scan on booking_event_history");
    }

    private static void seed(Statement s) throws SQLException {
        // Rows only: triggers and foreign keys are not what is measured here.
        s.execute("SET session_replication_role = replica");
        s.execute("INSERT INTO booking_request(id, offer_id, partner_id, consumer_subject, slot_start, street, apartment, status,"
                + " idempotency_key, slot_minutes, created_at, order_number)"
                + " SELECT md5('b' || i)::uuid, md5('o' || i)::uuid, md5('p')::uuid, 'client-' || (i % 500), now() + i * interval '1 minute',"
                + " 'Street', '1', 'completed', 'k' || i, 60, now() - i * interval '1 minute', 'ZG-' || i FROM generate_series(1, 20000) i");
        s.execute("INSERT INTO booking_event(booking_id, actor_role, actor_subject, action, to_status, created_at)"
                + " SELECT md5('b' || i)::uuid, 'system', 'system', CASE WHEN i % 100 = 0 THEN 'auto_decline' ELSE 'create' END,"
                + " 'completed', now() - i * interval '1 minute' FROM generate_series(1, 20000) i");
        s.execute("INSERT INTO payment_intent(id, order_id, consumer_subject, provider, amount_tenge, status, mode)"
                + " SELECT md5('i' || i)::uuid, md5('b' || i)::uuid, 'client', 'mock', 1000, 'succeeded', 'online'"
                + " FROM generate_series(1, 20000) i");
        s.execute("RESET session_replication_role");
    }

    private static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword()).target(target)
                .configuration(Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
    }

    private static Connection connect() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword());
    }

    private static String plan(String sql) throws SQLException {
        return String.join("\n", rows("EXPLAIN (ANALYZE) " + sql));
    }

    private static List<String> rows(String sql) throws SQLException {
        try (var c = connect(); var s = c.createStatement(); ResultSet rs = s.executeQuery(sql)) {
            List<String> first = new ArrayList<>();
            while (rs.next()) first.add(rs.getString(1));
            return first;
        }
    }
}
