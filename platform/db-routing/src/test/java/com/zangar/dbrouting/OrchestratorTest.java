package com.zangar.dbrouting;

import static org.assertj.core.api.Assertions.assertThat;

import com.zangar.dbrouting.migration.MigrationOrchestrator;
import com.zangar.dbrouting.migration.MigrationTarget;
import com.zangar.dbrouting.migration.TargetReport;
import com.zangar.dbrouting.migration.TargetReport.Status;
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.SQLException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.jdbc.core.JdbcTemplate;

class OrchestratorTest {
    private final Cluster cluster = Cluster.get();
    private final MigrationOrchestrator orchestrator = new MigrationOrchestrator(Cluster.DOMAIN_LOCATIONS);

    private MigrationTarget fresh(String domain, String server) {
        var shard = cluster.shard(server);
        String database = "o_" + UUID.randomUUID().toString().replace("-", "");
        shard.sql().execute("CREATE DATABASE " + database);
        return MigrationTarget.shard(database, domain, database, Cluster.dataSource(shard.container(), database));
    }

    private static boolean tableExists(MigrationTarget target, String table) {
        return new JdbcTemplate(target.dataSource()).queryForObject("SELECT to_regclass(?) IS NOT NULL",
                Boolean.class, table);
    }

    @Test
    void dryRunListsPendingThenApplyIsRepeatableWithSeparateHistories() {
        var home = fresh("home", "home-1");
        var beauty = fresh("beauty", "beauty-1");
        var dry = orchestrator.dryRun(List.of(home, beauty));
        assertThat(dry).extracting(TargetReport::status).containsOnly(Status.PENDING);
        assertThat(dry.getFirst().migrations()).hasSize(3).last().asString().startsWith("flyway_history_home:1");
        assertThat(tableExists(home, "route_fence")).isFalse();

        assertThat(orchestrator.migrate(List.of(home, beauty))).extracting(TargetReport::status)
                .containsOnly(Status.APPLIED);
        assertThat(tableExists(home, "booking")).isTrue();
        assertThat(tableExists(home, "appointment")).isFalse();
        assertThat(tableExists(beauty, "appointment")).isTrue();
        assertThat(tableExists(beauty, "booking")).isFalse();
        assertThat(tableExists(beauty, "flyway_history_home")).isFalse();
        assertThat(orchestrator.migrate(List.of(home, beauty))).allSatisfy(r -> assertThat(r.migrations()).isEmpty());
    }

    @Test
    void neverAppliesADomainToAnothersDatabase() {
        var home = fresh("home", "home-1");
        orchestrator.migrate(List.of(home));
        var wrong = MigrationTarget.shard("wrong", "beauty", home.database(), home.dataSource());
        assertThat(orchestrator.migrate(List.of(wrong)).getFirst().error()).contains("belongs to domain home");
        assertThat(tableExists(home, "appointment")).isFalse();

        var empty = fresh("home", "home-1");
        var reports = orchestrator.migrate(List.of(empty,
                MigrationTarget.shard("twice", "beauty", empty.database(), empty.dataSource())));
        assertThat(reports).extracting(TargetReport::status).containsExactly(Status.SKIPPED, Status.FAILED);
        assertThat(tableExists(empty, "route_fence")).isFalse();

        var platformAsShard = MigrationTarget.shard("p", "home", "p", cluster.platform);
        assertThat(orchestrator.migrate(List.of(platformAsShard)).getFirst().error()).contains("platform database");
        var shardAsPlatform = MigrationTarget.platform("s", "s", home.dataSource());
        assertThat(orchestrator.migrate(List.of(shardAsPlatform)).getFirst().error()).contains("domain shard");
        var unknown = fresh("taxi", "home-1");
        assertThat(orchestrator.migrate(List.of(unknown)).getFirst().error()).contains("no migration location");
    }

    @Test
    void stopsOnFailureAndRefusesDriftedHistory(@TempDir Path dir) throws IOException {
        Files.writeString(dir.resolve("V1__ok.sql"), "CREATE TABLE one (id int);");
        Files.writeString(dir.resolve("V2__boom.sql"), "SELECT 1 / 0;");
        var broken = new MigrationOrchestrator(Map.of("home", "filesystem:" + dir));
        var first = fresh("home", "home-1");
        var second = fresh("home", "home-2");
        var reports = broken.migrate(List.of(first, second));
        assertThat(reports).extracting(TargetReport::status).containsExactly(Status.FAILED, Status.SKIPPED);
        assertThat(reports.getFirst().migrations()).as("shared part and the domain V1 were committed")
                .containsExactly("flyway_history_shared:2 fencing and events",
                        "flyway_history_shared:5 schema state", "flyway_history_home:1 ok");
        assertThat(tableExists(second, "route_fence")).isFalse();

        Files.writeString(dir.resolve("V2__boom.sql"), "SELECT 1;");
        assertThat(broken.migrate(List.of(first, second))).extracting(TargetReport::status)
                .containsOnly(Status.APPLIED);
        Files.writeString(dir.resolve("V1__ok.sql"), "CREATE TABLE changed (id int);");
        var drift = broken.migrate(List.of(first));
        assertThat(drift.getFirst().status()).isEqualTo(Status.FAILED);
        assertThat(drift.getFirst().error()).contains("flyway_history_home");
    }

    @Test
    void aSecondRunCannotEnterALockedDatabase() throws SQLException {
        var home = fresh("home", "home-2");
        try (Connection holder = home.dataSource().getConnection()) {
            holder.createStatement().execute("SELECT pg_advisory_lock(" + 0x5A52_4D49_4752L + ")");
            var report = orchestrator.migrate(List.of(home)).getFirst();
            assertThat(report.status()).isEqualTo(Status.FAILED);
            assertThat(report.error()).contains("lock");
            assertThat(tableExists(home, "route_fence")).isFalse();
        }
        assertThat(orchestrator.migrate(List.of(home)).getFirst().status()).isEqualTo(Status.APPLIED);
    }
}
