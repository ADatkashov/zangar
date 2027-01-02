package com.zangar.homeservices.boundaries;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.TreeMap;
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
 * Upgrade of a seeded V89 database to V90 (cross-boundary foreign keys removed), the previous release on the upgraded
 * schema, the orphan check and the documented restore. Ordered: the tests build on each other.
 */
@TestMethodOrder(MethodOrderer.OrderAnnotation.class)
@DisabledIfEnvironmentVariable(named = "ZANGAR_TEST_DB_URL", matches = ".*")
class CrossBoundaryMigrationTest {
    static final PostgreSQLContainer<?> PG = new PostgreSQLContainer<>("postgres:17");
    static final List<String> REMOVED = List.of(
            "business_application_partner_id_fkey", "home_banner_campaign_id_fkey", "mkt_promo_redemption_order_id_fkey",
            "notification_outbox_device_id_fkey", "partner_member_specialist_id_fkey", "support_request_booking_id_fkey",
            "thread_photo_dispute_id_fkey", "thread_photo_dispute_message_id_fkey");
    static final List<String> TABLES = List.of("business_application", "home_banner", "mkt_promo_redemption",
            "notification_device", "notification_outbox", "partner_member", "support_request", "thread_photo");
    static final String ID = "00000001-0000-0000-0000-0000000000";
    static final String NEWER_MARKETING_TABLES =
            ".*mkt_(budget|ad_spend|spend|emergency|partner_|competitor|market_|automation|followup|content_|ai_agent_|audience_|provider_|deep_link).*";

    /** Every removed reference holds a real value; the city-key seed covers orders, devices, disputes and deliveries. */
    static final String REFERENCES = """
            INSERT INTO business_application (id, subject, status, partner_id) VALUES (gen_random_uuid(), 'ba', 'ACTIVE', '${id}01');
            INSERT INTO mkt_campaign (id, name, objective, channel, created_by) VALUES ('${id}a1', 'c', 'awareness', 'in_app_banner', 'op');
            UPDATE home_banner SET campaign_id = '${id}a1' WHERE id = (SELECT min(id::text)::uuid FROM home_banner);
            INSERT INTO mkt_promo_code (id, code, kind, value, starts_at, ends_at, created_by)
            VALUES ('${id}a2', 'SEED10', 'fixed', 10, now(), now() + interval '1 day', 'op');
            INSERT INTO mkt_promo_redemption (id, promo_id, order_id, consumer_subject, status, order_amount_tenge, discount_tenge,
                    platform_funded_tenge, partner_funded_tenge)
            VALUES (gen_random_uuid(), '${id}a2', '${id}04', 'client-1', 'reserved', 1000, 10, 10, 0);
            INSERT INTO partner_member (subject, partner_id, specialist_id) VALUES ('member', '${id}01', '${id}03');
            INSERT INTO support_request (id, owner_subject, category, booking_id, message) VALUES ('${id}a3', 'client-1', 'order', '${id}04', 'hello');
            INSERT INTO thread_photo (id, owner_subject, dispute_id, dispute_message_id, content_type, size_bytes, storage_key)
            SELECT gen_random_uuid(), 'client-1', dispute_id, id, 'image/png', 1, 'tp' FROM dispute_message LIMIT 1;
            """.replace("${id}", ID);

    static Map<String, String> constraintsBefore;
    static Map<String, String> dataBefore;

    @BeforeAll
    static void upgrade() throws Exception {
        PG.start();
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), PG.getUsername(), PG.getPassword()); var s = c.createStatement()) {
            s.execute("CREATE ROLE svc_migrator LOGIN PASSWORD 'mig'");
            s.execute("CREATE ROLE svc_app LOGIN NOINHERIT PASSWORD 'app'");
            s.execute("ALTER DATABASE " + PG.getDatabaseName() + " OWNER TO svc_migrator");
            s.execute("GRANT ALL ON SCHEMA public TO svc_migrator");
        }
        flyway("89");
        try (var in = CrossBoundaryMigrationTest.class.getResourceAsStream("/city-key/seed.sql")) {
            migrator(new String(in.readAllBytes(), StandardCharsets.UTF_8).replace("${n}", "1"));
        }
        migrator(REFERENCES);
        constraintsBefore = foreignKeys();
        dataBefore = data();
        flyway("90");
    }

    @AfterAll
    static void stop() {
        PG.stop();
    }

    @Test @Order(1)
    void onlyTheEightBoundaryKeysAreRemovedAndNoRowChanges() throws Exception {
        var after = foreignKeys();
        var removed = new TreeMap<>(constraintsBefore);
        removed.keySet().removeAll(after.keySet());
        assertThat(removed.keySet()).containsExactlyElementsOf(REMOVED);
        var kept = new TreeMap<>(constraintsBefore);
        kept.keySet().removeAll(removed.keySet());
        assertThat(after).isEqualTo(kept);
        assertThat(data()).isEqualTo(dataBefore);
        assertThat(orphans()).isEmpty();
    }

    @Test @Order(2)
    void previousReleaseDeviceRemovalStillRemovesItsDeliveries() throws Exception {
        // This schema predates the marketing tables of V93 to V95 and V104, the V96 security, V120 global channel V123 privacy and V133 time-off tables, so their grant lines are left out.
        migrator(Files.readString(Path.of("src/main/resources/ops/runtime-grants.sql")).replace(":runtime_role", "svc_app")
                .lines().filter(l -> !l.matches(NEWER_MARKETING_TABLES) && !l.matches(".*(security_|risk_|fraud_|_restriction|verification_|legal_|account_data_|global_|specialist_time_off).*"))
                .collect(java.util.stream.Collectors.joining("\n")));
        try (var c = DriverManager.getConnection(PG.getJdbcUrl(), "svc_app", "app"); var s = c.createStatement()) {
            s.execute("INSERT INTO notification_device (id, subject, app, installation_id, token, locale) VALUES "
                    + "('" + ID + "b1', 'gone', 'client', gen_random_uuid(), 'token-gone-0123456789-0123456789', 'ru')");
            s.execute("INSERT INTO notification_outbox (event_key, action, device_id, subject, app) "
                    + "VALUES ('gone', 'confirm', '" + ID + "b1', 'gone', 'client')");
            s.execute("DELETE FROM notification_device WHERE subject = 'gone'");
            assertThatThrownBy(() -> s.execute("SELECT * FROM cross_boundary_orphans()"))
                    .isInstanceOfSatisfying(SQLException.class, e -> assertThat(e.getSQLState()).isEqualTo("42501"));
        }
        assertThat(text("SELECT count(*) FROM notification_outbox WHERE subject = 'gone'")).isEqualTo("0");
    }

    @Test @Order(3)
    void everyRemovedKeyHasItsOrphanCheckAndRestoreRefusesOrphans() throws Exception {
        String x = ID + "ff";
        migrator("""
                INSERT INTO business_application (id, subject, status, partner_id) VALUES (gen_random_uuid(), 'orphan', 'ACTIVE', '${x}');
                INSERT INTO home_banner (id, title_ru, title_kk, title_en, subtitle_ru, subtitle_kk, subtitle_en, cta_ru, cta_kk,
                        cta_en, action_type, campaign_id)
                VALUES ('${x}', 't', 't', 't', 's', 's', 's', 'c', 'c', 'c', 'catalog', '${x}');
                INSERT INTO mkt_promo_redemption (id, promo_id, order_id, consumer_subject, status, order_amount_tenge, discount_tenge,
                        platform_funded_tenge, partner_funded_tenge)
                VALUES ('${x}', '${id}a2', '${x}', 'orphan', 'reserved', 1000, 10, 10, 0);
                INSERT INTO partner_member (subject, partner_id, specialist_id) VALUES ('orphan', '${id}01', '${x}');
                INSERT INTO support_request (id, owner_subject, category, booking_id, message) VALUES ('${x}', 'orphan', 'order', '${x}', 'hello');
                INSERT INTO thread_photo (id, owner_subject, dispute_id, dispute_message_id, content_type, size_bytes, storage_key)
                VALUES ('${x}', 'orphan', '${x}', '${x}', 'image/png', 1, 'orphan');
                INSERT INTO notification_outbox (event_key, action, device_id, subject, app) VALUES ('orphan', 'confirm', '${x}', 'orphan', 'client');
                """.replace("${x}", x).replace("${id}", ID));
        assertThat(orphans()).containsExactly("business_application.partner_id=1", "home_banner.campaign_id=1",
                "mkt_promo_redemption.order_id=1", "notification_outbox.device_id=1", "partner_member.specialist_id=1",
                "support_request.booking_id=1", "thread_photo.dispute_id=1", "thread_photo.dispute_message_id=1");
        assertThatThrownBy(CrossBoundaryMigrationTest::restore).hasMessageContaining("resolve the rows");
        assertThat(foreignKeys()).doesNotContainKeys(REMOVED.toArray(String[]::new));
        // Removes only the rows this test added.
        migrator("""
                DELETE FROM business_application WHERE subject = 'orphan';
                DELETE FROM home_banner WHERE id = '${x}';
                DELETE FROM mkt_promo_redemption WHERE id = '${x}';
                DELETE FROM partner_member WHERE subject = 'orphan';
                DELETE FROM support_request WHERE id = '${x}';
                DELETE FROM thread_photo WHERE id = '${x}';
                DELETE FROM notification_outbox WHERE subject = 'orphan';
                """.replace("${x}", x));
    }

    @Test @Order(4)
    void restoreScriptBringsBackTheExactConstraints() throws Exception {
        restore();
        assertThat(foreignKeys()).isEqualTo(constraintsBefore);
    }

    /** The statements of the ops script, one at a time, as psql runs them. */
    static void restore() throws Exception {
        String script = Files.readString(Path.of("src/main/resources/ops/restore-cross-boundary-foreign-keys.sql"))
                .replaceAll("(?m)^--.*$", "");
        try (var c = connection(); var s = c.createStatement()) {
            var statements = java.util.regex.Pattern.compile("(?s)\\s*(DO \\$\\$.*?\\$\\$|[^;]+);").matcher(script);
            while (statements.find()) s.execute(statements.group(1));
        }
    }

    static void flyway(String target) {
        Flyway.configure().dataSource(PG.getJdbcUrl(), "svc_migrator", "mig").target(target)
                // As in application.yml: V88 builds indexes concurrently and would wait for Flyway's own transactional lock.
                .configuration(Map.of("flyway.postgresql.transactional.lock", "false")).load().migrate();
    }

    static Connection connection() throws SQLException {
        return DriverManager.getConnection(PG.getJdbcUrl(), "svc_migrator", "mig");
    }

    static void migrator(String sql) throws SQLException {
        try (var c = connection(); var s = c.createStatement()) {
            s.execute(sql);
        }
    }

    static String text(String sql) throws SQLException {
        try (var c = connection(); var s = c.createStatement(); var rs = s.executeQuery(sql)) {
            rs.next();
            return rs.getString(1);
        }
    }

    static Map<String, String> foreignKeys() throws SQLException {
        var out = new TreeMap<String, String>();
        try (var c = connection(); var s = c.createStatement(); var rs = s.executeQuery(
                "SELECT conname, conrelid::regclass || ' ' || pg_get_constraintdef(oid) || ' ' || convalidated "
                        + "FROM pg_constraint WHERE contype = 'f' AND conparentid = 0")) {
            while (rs.next()) out.put(rs.getString(1), rs.getString(2));
        }
        return out;
    }

    static Map<String, String> data() throws SQLException {
        var out = new TreeMap<String, String>();
        for (String table : TABLES) {
            out.put(table, text("SELECT count(*) || ':' || md5(coalesce(string_agg(t::text, ';' ORDER BY t::text), '')) FROM "
                    + table + " t"));
        }
        return out;
    }

    static List<String> orphans() throws SQLException {
        var out = new ArrayList<String>();
        try (var c = connection(); var s = c.createStatement(); var rs = s.executeQuery(
                "SELECT child || '.' || ref_column || '=' || orphans FROM cross_boundary_orphans() WHERE orphans > 0 ORDER BY 1")) {
            while (rs.next()) out.add(rs.getString(1));
        }
        return out;
    }
}
