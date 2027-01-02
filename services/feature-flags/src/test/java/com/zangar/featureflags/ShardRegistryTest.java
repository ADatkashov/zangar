package com.zangar.featureflags;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.jwt;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

import com.zangar.dbrouting.RoutingException;
import com.zangar.dbrouting.registry.CachedRegistry;
import com.zangar.dbrouting.registry.CityIds;
import com.zangar.dbrouting.registry.SnapshotCodec;
import com.zangar.dbrouting.registry.SnapshotRegistrySource;
import com.zangar.dbrouting.routing.Access;
import com.zangar.dbrouting.routing.RouteKey;
import com.zangar.dbrouting.routing.ShardRouter;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Clock;
import java.time.Duration;
import java.util.List;
import java.util.UUID;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.test.web.servlet.request.SecurityMockMvcRequestPostProcessors.JwtRequestPostProcessor;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.springframework.test.web.servlet.MockMvc;
import org.testcontainers.containers.PostgreSQLContainer;
import tools.jackson.databind.ObjectMapper;

/**
 * The registry on a real PostgreSQL, prepared as production is: the real {@code migrate} profile, then the shipped
 * grant scripts, then the service running as the runtime role.
 */
@SpringBootTest(properties = {"zangar.registry.metrics-initial-delay=PT0S", "zangar.registry.metrics-interval=PT0.2S",
        "management.prometheus.metrics.export.enabled=true"})
@AutoConfigureMockMvc
class ShardRegistryTest {
    private static final PostgreSQLContainer<?> POSTGRES = new PostgreSQLContainer<>("postgres:17");
    private static final String APP = "flags_app";
    private static final String APP_PASSWORD = "pw-" + UUID.randomUUID();
    private static final String SIGNING_KEY = "test-signing-key-" + UUID.randomUUID();
    private static final UUID ALMATY = CityIds.of("almaty");

    static {
        POSTGRES.start();
        migrate();
        psql("CREATE ROLE " + APP + " LOGIN PASSWORD '" + APP_PASSWORD + "' NOINHERIT;"
                + "REVOKE CREATE, TEMP ON DATABASE " + POSTGRES.getDatabaseName() + " FROM PUBLIC;"
                + "GRANT CONNECT ON DATABASE " + POSTGRES.getDatabaseName() + " TO " + APP);
        script("runtime-grants.sql");
    }

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry r) {
        r.add("DB_URL", POSTGRES::getJdbcUrl);
        r.add("DB_USER", () -> APP);
        r.add("DB_PASSWORD", () -> APP_PASSWORD);
        r.add("OIDC_ISSUER", () -> "https://issuer.test");
        r.add("OIDC_AUDIENCE", () -> "zangar-api");
        r.add("OIDC_JWK_SET_URI", () -> "http://localhost:9/jwks");
        r.add("ZANGAR_REGISTRY_READERS", () -> "reader-1");
    }

    @Autowired MockMvc mvc;
    @Autowired JdbcClient runtime;

    private static final ObjectMapper JSON = new ObjectMapper();

    private static void migrate() {
        new SpringApplicationBuilder(Application.class).profiles("migrate").web(WebApplicationType.NONE)
                .run("--DB_URL=" + POSTGRES.getJdbcUrl(), "--MIGRATION_USER=" + POSTGRES.getUsername(),
                        "--MIGRATION_PASSWORD=" + POSTGRES.getPassword()).close();
    }

    private static void psql(String sql) {
        exec("-c", sql);
    }

    private static void script(String name) {
        try {
            POSTGRES.copyFileToContainer(org.testcontainers.utility.MountableFile
                    .forClasspathResource("ops/" + name), "/tmp/" + name);
        } catch (RuntimeException e) {
            throw new IllegalStateException(name, e);
        }
        exec("-v", "runtime_role=" + APP, "-1", "-f", "/tmp/" + name);
    }

    private static void exec(String... args) {
        var command = new java.util.ArrayList<>(List.of("psql", "-v", "ON_ERROR_STOP=1", "-U",
                POSTGRES.getUsername(), "-d", POSTGRES.getDatabaseName()));
        command.addAll(List.of(args));
        try {
            var result = POSTGRES.execInContainer(command.toArray(String[]::new));
            if (result.getExitCode() != 0) {
                throw new AssertionError(result.getStderr());
            }
        } catch (java.io.IOException | InterruptedException e) {
            throw new IllegalStateException(e);
        }
    }

    private static JdbcClient owner() {
        var source = new org.springframework.jdbc.datasource.DriverManagerDataSource(POSTGRES.getJdbcUrl(),
                POSTGRES.getUsername(), POSTGRES.getPassword());
        return JdbcClient.create(source);
    }

    @BeforeAll
    static void registry() {
        var db = owner();
        UUID country = UUID.randomUUID();
        UUID region = UUID.randomUUID();
        db.sql("INSERT INTO country VALUES (?, 'KZ', 'Kazakhstan')").params(country).update();
        db.sql("INSERT INTO region VALUES (?, ?, 'r', 'Region')").params(region, country).update();
        db.sql("INSERT INTO city (id, region_id, slug, name) VALUES (city_id_of('almaty'), ?, 'almaty', 'Almaty')")
                .params(region).update();
        for (String domain : List.of("home", "beauty")) {
            UUID database = UUID.randomUUID();
            UUID physical = UUID.randomUUID();
            UUID logical = UUID.randomUUID();
            db.sql("INSERT INTO business_domain VALUES (?, ?)").params(domain, domain).update();
            db.sql("INSERT INTO domain_database VALUES (?, ?, 'main')").params(database, domain).update();
            db.sql("INSERT INTO physical_shard (id, domain_database_id, domain_code, code, jdbc_url,"
                    + " username_secret_ref, password_secret_ref) VALUES (?, ?, ?, ?, ?, 'env:SHARD_USER',"
                    + " 'env:SHARD_PASSWORD')")
                    .params(physical, database, domain, domain + "-1", "jdbc:postgresql://db.invalid/" + domain)
                    .update();
            db.sql("INSERT INTO logical_shard VALUES (?, ?, ?, ?)")
                    .params(logical, domain, domain + "-l1", physical).update();
            db.sql("INSERT INTO domain_city_route (domain_code, city_id, logical_shard_id) VALUES (?, ?, ?)")
                    .params(domain, ALMATY, logical).update();
        }
    }

    private static JwtRequestPostProcessor control(String subject, String... audience) {
        return jwt().jwt(j -> j.subject(subject).audience(List.of(audience)))
                .authorities(new SimpleGrantedAuthority("ROLE_control"));
    }

    private static JwtRequestPostProcessor reader() {
        return control("reader-1", "zangar-api", "zangar-control-api");
    }

    @Test
    void cityIdIsTheOneTheDomainDatabasesDerive() {
        // Value of city_id_of('almaty') in Home Services V89, computed by PostgreSQL there and here.
        assertThat(owner().sql("SELECT city_id_of('almaty')").query(UUID.class).single()).isEqualTo(ALMATY);
        assertThatThrownBy(() -> owner().sql("INSERT INTO city (id, region_id, slug, name)"
                + " SELECT ?, id, 'astana', 'Astana' FROM region").params(UUID.randomUUID()).update())
                .hasMessageContaining("city_id_derived");
    }

    @Test
    void theRegistryHoldsNoCredentials() {
        for (String change : List.of("password_secret_ref = 'hunter2:Passw0rd'", "username_secret_ref = 'admin'",
                "jdbc_url = 'jdbc:postgresql://db.invalid/home?password=x'",
                "jdbc_url = 'jdbc:postgresql://u:p@db.invalid/home'")) {
            assertThatThrownBy(() -> owner().sql("UPDATE physical_shard SET " + change + " WHERE code = 'home-1'")
                    .update()).hasMessageContaining("check constraint");
        }
    }

    @Test
    void everyChangeIsAuditedAndTheAuditCannotBeRewritten() {
        var db = owner();
        long before = db.sql("SELECT count(*) FROM registry_audit").query(Long.class).single();
        db.sql("UPDATE physical_shard SET pool_max_size = 6 WHERE code = 'home-1'").update();
        assertThat(db.sql("SELECT count(*) FROM registry_audit").query(Long.class).single()).isEqualTo(before + 1);
        assertThat(db.sql("SELECT changed_by || ' ' || (old_row ->> 'pool_max_size') || '>' ||"
                + " (new_row ->> 'pool_max_size') FROM registry_audit ORDER BY id DESC LIMIT 1")
                .query(String.class).single()).isEqualTo(POSTGRES.getUsername() + " 5>6");
        for (String attack : List.of("UPDATE registry_audit SET changed_by = 'x'", "DELETE FROM registry_audit",
                "TRUNCATE registry_audit", "TRUNCATE routing_history", "TRUNCATE domain_city_route",
                "DELETE FROM routing_history", "TRUNCATE city CASCADE")) {
            assertThatThrownBy(() -> db.sql(attack).update()).hasMessageContaining("append-only");
        }
    }

    @Test
    void theRuntimeRoleOnlyReads() {
        script("check-runtime-grants.sql");
        for (String write : List.of("UPDATE physical_shard SET state = 'DISABLED'",
                "UPDATE domain_city_route SET state = 'DISABLED'", "DELETE FROM city",
                "INSERT INTO registry_audit (table_name, operation, changed_by) VALUES ('x', 'x', 'x')",
                "SELECT * FROM flyway_history_platform", "SELECT * FROM global_entity_copy")) {
            assertThatThrownBy(() -> runtime.sql(write).query().listOfRows())
                    .hasStackTraceContaining("permission denied");
        }
    }

    @Test
    void theGrantCheckRefusesARuntimeRoleThatCanReadTheGlobalCopy() {
        psql("GRANT SELECT ON global_entity_copy TO " + APP);
        try {
            assertThatThrownBy(() -> script("check-runtime-grants.sql")).hasMessageContaining("global entity copy");
        } finally {
            psql("REVOKE SELECT ON global_entity_copy FROM " + APP);
        }
    }

    @Test
    void repeatedMigrationChangesNothing() {
        migrate();
        assertThat(owner().sql("SELECT string_agg(version, ',' ORDER BY installed_rank) FROM flyway_history_platform"
                + " WHERE version <> '0'").query(String.class).single()).isEqualTo("1,3,4,6");
    }

    @Test
    void theExportedSnapshotRoutesInTheLibraryAndOnlyItsOwnDomain(@TempDir Path dir) throws Exception {
        Path file = dir.resolve("home.json");
        new SpringApplicationBuilder(Application.class).profiles("registry-export").web(WebApplicationType.NONE)
                .run("--DB_URL=" + POSTGRES.getJdbcUrl(), "--DB_USER=" + APP, "--DB_PASSWORD=" + APP_PASSWORD,
                        "--REGISTRY_DOMAIN=home", "--REGISTRY_SIGNING_KEY=" + SIGNING_KEY,
                        "--REGISTRY_SNAPSHOT_FILE=" + file).close();

        var codec = new SnapshotCodec(SIGNING_KEY);
        var registry = new CachedRegistry(SnapshotRegistrySource.file(file, codec), Duration.ofMinutes(1),
                Duration.ofMinutes(5), Clock.systemUTC());
        var router = new ShardRouter(registry);
        var shard = router.resolve(new RouteKey("home", ALMATY), Access.WRITE);
        assertThat(shard.toString()).contains("home-1");
        assertThat(registry.version()).hasValue(codec.decode(Files.readString(file)).version());
        assertThatThrownBy(() -> router.resolve(new RouteKey("beauty", ALMATY), Access.READ))
                .isInstanceOf(RoutingException.Unroutable.class);
        assertThat(Files.readString(file)).doesNotContain("beauty", APP_PASSWORD, SIGNING_KEY);
        assertThatThrownBy(() -> new SnapshotCodec("y".repeat(32)).decode(Files.readString(file)))
                .hasMessageContaining("signature");
    }

    @Test
    void unfinishedCityMovesAreMetricsWithoutCityNames() throws Exception {
        var db = owner();
        UUID id = UUID.randomUUID();
        db.sql("INSERT INTO shard_migration (id, domain_code, city_id, source_logical_id, target_logical_id, status,"
                + " started_at) SELECT ?, 'home', ?, id, id, 'FENCED', current_timestamp - interval '1 hour'"
                + " FROM logical_shard WHERE code = 'home-l1'").params(id, ALMATY).update();
        db.sql("UPDATE domain_city_route SET state = 'MIGRATING' WHERE domain_code = 'home' AND city_id = ?")
                .param(ALMATY).update();
        try {
            String during = scrapeAfterSample();
            assertThat(value(during, "zangar_city_move_up")).isEqualTo(1);
            assertThat(value(during, "zangar_city_move_open{domain=\"home\",status=\"FENCED\"}")).isEqualTo(1);
            assertThat(value(during, "zangar_city_move_open_seconds{domain=\"home\",status=\"FENCED\"}"))
                    .isGreaterThan(3500);
            assertThat(value(during, "zangar_city_move_orphaned_routes{domain=\"home\"}")).isZero();
            assertThat(during).doesNotContain("almaty", ALMATY.toString(), id.toString());

            db.sql("UPDATE shard_migration SET status = 'ROLLED_BACK' WHERE id = ?").param(id).update();
            String partial = scrapeAfterSample();
            assertThat(value(partial, "zangar_city_move_open{domain=\"home\",status=\"FENCED\"}")).isZero();
            assertThat(value(partial, "zangar_city_move_orphaned_routes{domain=\"home\"}")).isEqualTo(1);
        } finally {
            db.sql("UPDATE domain_city_route SET state = 'ACTIVE' WHERE domain_code = 'home' AND city_id = ?")
                    .param(ALMATY).update();
            db.sql("DELETE FROM shard_migration WHERE id = ?").param(id).update();
        }
        assertThat(value(scrapeAfterSample(), "zangar_city_move_closed_seconds{domain=\"home\"}")).isZero();
    }

    /** The sample runs on its own timer; wait for the next one. */
    private String scrapeAfterSample() throws Exception {
        Thread.sleep(600);
        return mvc.perform(get("/actuator/prometheus").with(jwt()
                        .authorities(new SimpleGrantedAuthority("ROLE_metrics-reader"))))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
    }

    private static double value(String scrape, String series) {
        return scrape.lines().filter(line -> line.startsWith(series + " "))
                .mapToDouble(line -> Double.parseDouble(line.substring(series.length() + 1))).findFirst()
                .orElseThrow(() -> new AssertionError("no series " + series));
    }

    @Test
    void migrationHistoryNamesShardsAndStatusButNotTheJournal() throws Exception {
        var db = owner();
        UUID id = UUID.randomUUID();
        db.sql("INSERT INTO shard_migration (id, domain_code, city_id, source_logical_id, target_logical_id, status)"
                + " SELECT ?, 'home', ?, id, id, 'DRY_RUN' FROM logical_shard WHERE code = 'home-l1'")
                .params(id, ALMATY).update();
        db.sql("INSERT INTO shard_migration_event (migration_id, step, detail) VALUES (?, 's', 'journal-text')")
                .params(id).update();

        String body = mvc.perform(get("/api/v1/control/shard-registry/migrations?limit=1000").with(reader()))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        var row = JSON.readTree(body).get(0);
        assertThat(row.get("id").asString()).isEqualTo(id.toString());
        assertThat(row.get("domain").asString()).isEqualTo("home");
        assertThat(row.get("citySlug").asString()).isEqualTo("almaty");
        assertThat(row.get("sourceShard").asString()).isEqualTo("home-l1");
        assertThat(row.get("targetShard").asString()).isEqualTo("home-l1");
        assertThat(row.get("status").asString()).isEqualTo("DRY_RUN");
        assertThat(row.get("finishedAt").isNull()).isTrue();
        assertThat(body).doesNotContain("journal-text", "jdbc", "env:");
    }

    @Test
    void onlyAListedControlOperatorReadsTheRegistry() throws Exception {
        for (String path : List.of("/api/v1/control/shard-registry", "/api/v1/control/shard-registry/changes",
                "/api/v1/control/shard-registry/migrations")) {
            mvc.perform(get(path)).andExpect(status().isUnauthorized());
            mvc.perform(get(path).with(control("other-operator", "zangar-control-api")))
                    .andExpect(status().isForbidden());
            mvc.perform(get(path).with(control("reader-1", "zangar-api"))).andExpect(status().isForbidden());
            mvc.perform(get(path).with(jwt().jwt(j -> j.subject("reader-1").audience(List.of("zangar-control-api")))
                    .authorities(new SimpleGrantedAuthority("ROLE_business")))).andExpect(status().isForbidden());
        }
        mvc.perform(post("/api/v1/control/shard-registry").with(reader())).andExpect(status().is4xxClientError());

        String overview = mvc.perform(get("/api/v1/control/shard-registry").with(reader()))
                .andExpect(status().isOk()).andReturn().getResponse().getContentAsString();
        assertThat(overview).contains("home-1", "beauty-1", "almaty", ALMATY.toString())
                .doesNotContain("jdbc", "env:", "SHARD_PASSWORD");
        var changes = JSON.readTree(mvc.perform(get("/api/v1/control/shard-registry/changes?limit=2")
                        .with(reader())).andExpect(status().isOk()).andReturn().getResponse().getContentAsString());
        assertThat(changes).hasSize(2);
        assertThat(changes.toString()).doesNotContain("jdbc", "env:");
    }
}
