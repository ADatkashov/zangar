package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.consumer.ProjectionHandler;
import com.zangar.globaldata.consumer.ProjectionSync;
import com.zangar.globaldata.http.HttpPlatform;
import io.micrometer.core.instrument.simple.SimpleMeterRegistry;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.file.Path;
import java.time.Duration;
import java.util.ArrayList;
import java.util.List;
import org.flywaydb.core.Flyway;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Timeout;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;
import org.testcontainers.utility.MountableFile;
import tools.jackson.databind.JsonNode;

/**
 * Both global modules switched on, over HTTP, as the least-privilege runtime role; the domain databases have the real
 * Home Services and Beauty schemas, so the export scripts are proven against what they will read.
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@Timeout(120)
abstract class ModuleTest {
    static final String CONTROL = "zangar-control-api";
    private static boolean domainsReady;

    @DynamicPropertySource
    static void properties(DynamicPropertyRegistry registry) {
        registry.add("DB_URL", () -> Environment.url("platform_db"));
        registry.add("DB_USER", () -> "platform_core_app");
        registry.add("DB_PASSWORD", () -> Environment.PASSWORD);
        registry.add("OIDC_ISSUER", () -> Environment.ISSUER);
        registry.add("OIDC_JWK_SET_URI", () -> Environment.identity("/jwks").toString());
        // The control chain needs the control audience; test tokens carry a single one.
        registry.add("OIDC_AUDIENCE", () -> CONTROL);
        registry.add("ZANGAR_CORE_CLIENTS", () -> "svc-home=home,svc-beauty=beauty,svc-other=other");
        registry.add("ZANGAR_CORE_CITIES_ENABLED", () -> "true");
        registry.add("ZANGAR_CORE_CITY_ADMINS", () -> "subject-admin");
        registry.add("ZANGAR_CORE_COMPANIES_ENABLED", () -> "true");
        registry.add("ZANGAR_CORE_COMPANY_ADMINS", () -> "subject-admin");
    }

    @LocalServerPort
    int port;

    final JdbcTemplate core = new JdbcTemplate(Environment.source("platform_db",
            Environment.POSTGRES.getUsername()));

    record Answer(int status, JsonNode body) { }

    @BeforeEach
    void clean() {
        Environment.admin("platform_db", "TRUNCATE core.company_audit, core.company_import_item, "
                + "core.company_import, core.company_profile, core.company, core.city_audit, core.city_import_item, "
                + "core.city_import, core.geo_city, core.geo_region, core.global_inbox, core.global_source_version, "
                + "core.global_state, core.global_stream");
    }

    // --- HTTP ---

    Answer call(String method, String path, String token, Object body) throws Exception {
        String json = body == null ? null : body instanceof String text ? text : Json.MAPPER.writeValueAsString(body);
        HttpRequest.Builder request = HttpRequest.newBuilder(URI.create("http://127.0.0.1:" + port + path))
                .header("Content-Type", "application/json")
                .method(method, json == null ? HttpRequest.BodyPublishers.noBody()
                        : HttpRequest.BodyPublishers.ofString(json));
        if (token != null) {
            request.header("Authorization", "Bearer " + token);
        }
        HttpResponse<String> response = HttpClient.newHttpClient()
                .send(request.build(), HttpResponse.BodyHandlers.ofString());
        return new Answer(response.statusCode(), response.body().isBlank() ? null : Json.parse(response.body()));
    }

    static String admin() {
        return Environment.token(CONTROL, "admin", List.of("control"));
    }

    static String operator() {
        return Environment.token(CONTROL, "operator", List.of("control"));
    }

    JsonNode ok(String method, String path, Object body) throws Exception {
        Answer answer = call(method, "/api/v1/control/" + path, admin(), body);
        assertThat(answer.status()).as("%s %s %s", method, path, answer.body()).isBetween(200, 201);
        return answer.body();
    }

    String refused(String method, String path, Object body, int status) throws Exception {
        Answer answer = call(method, "/api/v1/control/" + path, admin(), body);
        assertThat(answer.status()).as("%s %s %s", method, path, answer.body()).isEqualTo(status);
        return answer.body().path("code").asString("");
    }

    // --- a consuming domain ---

    /** A projection of one stream into the domain database: id and the state as text. */
    ProjectionSync projection(String stream, String client) {
        JdbcTemplate domain = new JdbcTemplate(Environment.source("domain_db", Environment.POSTGRES.getUsername()));
        domain.execute("CREATE TABLE IF NOT EXISTS " + stream + "_copy (id text PRIMARY KEY, state text NOT NULL)");
        domain.execute("TRUNCATE " + stream + "_copy, global_projection, global_cursor");
        HttpPlatform platform = new HttpPlatform(URI.create("http://127.0.0.1:" + port),
                () -> Environment.serviceToken(client), Duration.ofSeconds(10));
        return new ProjectionSync(Environment.source("domain_db", Environment.POSTGRES.getUsername()), platform,
                new ProjectionHandler() {
                    @Override
                    public String stream() {
                        return stream;
                    }

                    @Override
                    public void upsert(Envelope state, JdbcTemplate jdbc) {
                        jdbc.update("INSERT INTO " + stream + "_copy VALUES (?, ?) ON CONFLICT (id) DO UPDATE SET "
                                + "state = excluded.state", state.aggregateId(), state.payload().toString());
                    }

                    @Override
                    public void remove(String type, String id, JdbcTemplate jdbc) {
                        jdbc.update("DELETE FROM " + stream + "_copy WHERE id = ?", id);
                    }
                }, 2, new SimpleMeterRegistry());
    }

    List<String> copy(String stream) {
        return new JdbcTemplate(Environment.source("domain_db", Environment.POSTGRES.getUsername()))
                .queryForList("SELECT state FROM " + stream + "_copy ORDER BY id", String.class);
    }

    // --- the domain databases ---

    /** Home Services and Beauty with their own migrations, as the export scripts meet them. */
    static synchronized JdbcTemplate domain(String name) {
        if (!domainsReady) {
            for (String[] service : new String[][] {{"home_db", "home-services"}, {"beauty_db", "beauty"}}) {
                Environment.admin("postgres", "CREATE DATABASE " + service[0]);
                Flyway.configure().dataSource(Environment.source(service[0], Environment.POSTGRES.getUsername()))
                        .locations("filesystem:../" + service[1] + "/src/main/resources/db/migration").load()
                        .migrate();
            }
            domainsReady = true;
        }
        return new JdbcTemplate(Environment.source(name + "_db", Environment.POSTGRES.getUsername()));
    }

    /** Runs a script of resources/import with psql, exactly as an operator would, and returns its JSON. */
    static String export(String database, String script, String... variables) throws Exception {
        domain("home");
        String target = "/tmp/" + script;
        Environment.POSTGRES.copyFileToContainer(
                MountableFile.forHostPath(Path.of("src/main/resources/import", script)), target);
        List<String> command = new ArrayList<>(List.of("psql", "-v", "ON_ERROR_STOP=1", "-At", "-U",
                Environment.POSTGRES.getUsername(), "-d", database));
        for (String variable : variables) {
            command.add("-v");
            command.add(variable);
        }
        command.add("-f");
        command.add(target);
        var result = Environment.POSTGRES.execInContainer(command.toArray(String[]::new));
        if (result.getExitCode() != 0) {
            throw new IOException(result.getStderr());
        }
        return result.getStdout().strip();
    }
}
