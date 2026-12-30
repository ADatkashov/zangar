package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.zangar.dbrouting.globalcopy.GlobalCopy;
import com.zangar.dbrouting.globalcopy.GlobalCopyCli;
import com.zangar.dbrouting.globalcopy.GlobalTables;
import com.zangar.dbrouting.globalcopy.TableCheck;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import javax.sql.DataSource;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.postgresql.ds.PGSimpleDataSource;
import org.springframework.jdbc.core.JdbcTemplate;

/** Source and platform are different PostgreSQL servers; the source is a fresh database per test. */
class GlobalCopyTest {
    private final Cluster cluster = Cluster.get();
    private final List<String> tables = List.of("person", "pair");
    private String database;
    private DataSource source;
    private JdbcTemplate sql;
    private GlobalCopy copy;

    @BeforeEach
    void source() {
        var server = cluster.shard("home-1");
        database = "g_" + UUID.randomUUID().toString().replace("-", "");
        server.sql().execute("CREATE DATABASE " + database);
        source = Cluster.dataSource(server.container(), database);
        sql = new JdbcTemplate(source);
        sql.execute("CREATE TABLE booking_request (id int)");
        sql.execute("CREATE TABLE person (subject text PRIMARY KEY, gone int, name text, photo bytea, tags text[], "
                + "amount numeric(12,4), ratio double precision, meta jsonb, seen timestamptz, day date, "
                + "upper_name text GENERATED ALWAYS AS (upper(name)) STORED)");
        sql.execute("ALTER TABLE person DROP COLUMN gone");
        sql.execute("CREATE TABLE pair (a int, b text, PRIMARY KEY (b, a))");
        sql.update("INSERT INTO person (subject, name, photo, tags, amount, ratio, meta, seen, day) VALUES "
                + "('s-1', 'Әсел \"q\" \\ ,()', '\\x00ff10', '{x,\"y z\",NULL}', 10.5000, 0.1::float8 + 0.2::float8, "
                + "'{\"a\": null, \"n\": 1.50}', '2026-03-01 10:11:12.123456+05', 'infinity')");
        sql.update("INSERT INTO person (subject) VALUES ('s-2')");
        sql.update("INSERT INTO pair VALUES (1, 'k'), (2, 'k')");
        cluster.platformSql.update("DELETE FROM global_entity_copy");
        copy = new GlobalCopy(source, cluster.platform, "home");
    }

    private int copied() {
        return cluster.platformSql.queryForObject("SELECT count(*) FROM global_entity_copy", Integer.class);
    }

    @Test
    void copiesReconcilesAndRepeatsWithoutChangingAnything() {
        List<TableCheck> first = copy.copy(tables);
        assertThat(first).allMatch(TableCheck::matches).extracting(TableCheck::sourceRows).containsExactly(2, 2);
        var stamps = cluster.platformSql.queryForList("SELECT copied_at FROM global_entity_copy ORDER BY row_key");

        assertThat(copy.copy(tables)).isEqualTo(first);
        assertThat(copy.verify(tables)).isEqualTo(first);
        assertThat(cluster.platformSql.queryForList("SELECT copied_at FROM global_entity_copy ORDER BY row_key"))
                .isEqualTo(stamps);
    }

    @Test
    void reportsDriftOnEitherSideAndFollowsTheSourceOnTheNextCopy() {
        copy.copy(tables);
        sql.update("UPDATE person SET name = 'changed' WHERE subject = 's-2'");
        sql.update("DELETE FROM pair WHERE a = 1");
        sql.update("INSERT INTO pair VALUES (3, 'k')");

        // Tables already copied are checked even when the caller does not list them.
        var drift = copy.verify(List.of());
        assertThat(drift).noneMatch(TableCheck::matches);
        assertThat(drift).extracting(TableCheck::table, TableCheck::missing, TableCheck::extra, TableCheck::different)
                .containsExactly(org.assertj.core.groups.Tuple.tuple("pair", 1, 1, 0),
                        org.assertj.core.groups.Tuple.tuple("person", 0, 0, 1));
        assertThat(drift.toString()).contains("MISMATCH").doesNotContain("s-2", "changed");

        assertThat(copy.copy(tables)).allMatch(TableCheck::matches);
        assertThat(copied()).isEqualTo(4);

        cluster.platformSql.update("UPDATE global_entity_copy SET doc = jsonb_set(doc, '{amount}', '10.6') "
                + "WHERE doc ->> 'subject' = 's-1'");
        assertThat(copy.verify(tables)).filteredOn(c -> !c.matches()).extracting(TableCheck::different)
                .containsExactly(1);
    }

    @Test
    void aCopyThatWouldLoseAnythingIsRolledBackAsAWhole() {
        // json keeps its original spacing, jsonb does not: the restored row text differs.
        sql.execute("CREATE TABLE lossy (id int PRIMARY KEY, raw json)");
        sql.update("INSERT INTO lossy VALUES (1, '{ \"a\" :1 }')");
        assertThatThrownBy(() -> copy.copy(List.of("person", "lossy"))).isInstanceOf(RoutingException.class)
                .hasMessageContaining("nothing was written").hasMessageContaining("lossy")
                .hasMessageNotContaining("s-1");
        assertThat(copied()).isZero();
    }

    @Test
    void refusesAWrongSourceAMissingKeyAndAMissingTable() {
        assertThatThrownBy(() -> new GlobalCopy(source, cluster.platform, "beauty").copy(tables))
                .hasMessageContaining("not a beauty database");
        sql.execute("CREATE TABLE zr_database_identity (singleton boolean PRIMARY KEY, domain_code text)");
        sql.update("INSERT INTO zr_database_identity VALUES (true, 'beauty')");
        assertThatThrownBy(() -> copy.copy(tables)).hasMessageContaining("not a home database");
        sql.update("UPDATE zr_database_identity SET domain_code = 'home'");
        sql.execute("CREATE TABLE keyless (a int)");
        assertThatThrownBy(() -> copy.copy(List.of("keyless"))).hasMessageContaining("no primary key");
        assertThatThrownBy(() -> copy.copy(List.of("absent"))).hasMessageContaining("absent");
        assertThat(copied()).isZero();
    }

    @Test
    void rowSecurityNeverShortensACopy() {
        sql.execute("ALTER TABLE pair ENABLE ROW LEVEL SECURITY");
        sql.execute("CREATE POLICY one ON pair USING (a = 1)");
        String role = "reader_" + database.substring(2, 14);
        sql.execute("CREATE ROLE " + role + " LOGIN PASSWORD '" + Cluster.APP_PASSWORD + "'");
        sql.execute("GRANT SELECT ON booking_request, pair TO " + role);
        PGSimpleDataSource reader = (PGSimpleDataSource) Cluster.dataSource(cluster.shard("home-1").container(),
                database);
        reader.setUser(role);
        reader.setPassword(Cluster.APP_PASSWORD);
        assertThatThrownBy(() -> new GlobalCopy(reader, cluster.platform, "home").copy(List.of("pair")))
                .hasMessageContaining("SQLSTATE 42501");
    }

    @Test
    void manyRowsAreCheckedInBatchesAndDiscardRemovesOnlyThisDomain() {
        sql.update("INSERT INTO pair SELECT g, 'n' FROM generate_series(1, 1203) g");
        assertThat(copy.copy(List.of("pair")).getFirst().copyRows()).isEqualTo(1205);
        cluster.platformSql.update("INSERT INTO global_entity_copy VALUES ('beauty', 'x', '[1]', '{}')");
        assertThat(copy.discard()).isEqualTo(1205);
        assertThat(copied()).isEqualTo(1);
        assertThat(sql.queryForObject("SELECT count(*) FROM pair", Integer.class)).isEqualTo(1205);
    }

    @Test
    void personalDataIsOptInAndTheCommandNeedsExplicitSettings() {
        assertThat(GlobalTables.of("home", false))
                .containsExactly("city", "platform_maintenance", "vertical", "vertical_city");
        assertThat(GlobalTables.of("home", true)).contains("user_profile", "notification_device");
        assertThat(GlobalTables.of("beauty", false)).isEmpty();
        GlobalCopyCli cli = new GlobalCopyCli(Map.<String, String>of()::get);
        assertThatThrownBy(() -> cli.run(List.of("drop", "home"))).hasMessageStartingWith("usage:");
        assertThatThrownBy(() -> cli.run(List.of("copy", "home", "--all"))).hasMessageStartingWith("usage:");
        assertThatThrownBy(() -> cli.run(List.of("copy", "home"))).hasMessageContaining("SOURCE_DB_URL");
    }
}
