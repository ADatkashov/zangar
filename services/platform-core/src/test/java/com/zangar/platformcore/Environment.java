package com.zangar.platformcore;

import com.nimbusds.jose.JOSEException;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.RSASSASigner;
import com.nimbusds.jose.jwk.JWKSet;
import com.nimbusds.jose.jwk.RSAKey;
import com.nimbusds.jose.jwk.gen.RSAKeyGenerator;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import com.sun.net.httpserver.HttpServer;
import com.zangar.platformcore.config.PlatformMigrationConfig;
import java.io.IOException;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.Path;
import java.util.Date;
import java.util.List;
import org.flywaydb.core.Flyway;
import org.postgresql.ds.PGSimpleDataSource;
import org.springframework.jdbc.core.JdbcTemplate;
import org.testcontainers.postgresql.PostgreSQLContainer;
import org.testcontainers.utility.MountableFile;

/**
 * Disposable PostgreSQL provisioned as platform_db would be (feature-flags and the shard registry already in public,
 * least privilege roles), plus a domain database, plus a signing key served as the Identity JWKS and token endpoint.
 */
final class Environment {
    static final PostgreSQLContainer POSTGRES = new PostgreSQLContainer("postgres:17");
    static final String PASSWORD = "test-only-password";
    static final String ISSUER = "https://issuer.test";
    private static final RSAKey KEY;
    private static final HttpServer IDENTITY;

    static {
        try {
            KEY = new RSAKeyGenerator(2048).keyID("test").generate();
            IDENTITY = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        } catch (JOSEException | IOException e) {
            throw new IllegalStateException(e);
        }
        respond("/jwks", () -> new JWKSet(KEY.toPublicJWK()).toString());
        respond("/token", () -> "{\"expires_in\":300,\"access_token\":\""
                + serviceToken("svc-home") + "\"}");
        IDENTITY.start();
        POSTGRES.start();
        provision();
    }

    private Environment() { }

    private static void respond(String path, java.util.function.Supplier<String> body) {
        IDENTITY.createContext(path, exchange -> {
            byte[] bytes = body.get().getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, bytes.length);
            exchange.getResponseBody().write(bytes);
            exchange.close();
        });
    }

    static URI identity(String path) {
        return URI.create("http://127.0.0.1:" + IDENTITY.getAddress().getPort() + path);
    }

    private static void provision() {
        admin("postgres", "CREATE ROLE platform_migrator LOGIN CREATEROLE NOSUPERUSER NOCREATEDB PASSWORD '"
                + PASSWORD + "'");
        admin("postgres", "CREATE DATABASE platform_db OWNER platform_migrator");
        admin("postgres", "CREATE DATABASE domain_db");
        script("../../infrastructure/scripts/beauty-bootstrap-role.sql", "app=flags_app", "dbname=platform_db");
        script("../../infrastructure/scripts/beauty-bootstrap-role.sql", "app=platform_core_app",
                "dbname=platform_db");
        PGSimpleDataSource migrator = source("platform_db", "platform_migrator");
        // The other owner of platform_db first, as on a real server.
        Flyway.configure().dataSource(migrator)
                .locations("filesystem:../feature-flags/src/main/resources/db/migration").load().migrate();
        Flyway.configure().dataSource(migrator).table("flyway_history_platform").baselineOnMigrate(true)
                .baselineVersion("0")
                .locations("filesystem:../../platform/db-routing/src/main/resources/zangar-routing/db/migration/platform")
                .load().migrate();
        PlatformMigrationConfig.migrate(migrator);
        PlatformMigrationConfig.migrate(migrator);
        script("../feature-flags/src/main/resources/ops/runtime-grants.sql", "runtime_role=flags_app");
        script("src/main/resources/ops/runtime-grants.sql", "runtime_role=platform_core_app");
        admin("platform_db", "ALTER ROLE flags_app LOGIN");
        admin("platform_db", "ALTER ROLE platform_core_app LOGIN PASSWORD '" + PASSWORD + "'");
        // One deployed instance stays inside the role's limit; the cached contexts of the test run do not.
        admin("platform_db", "ALTER ROLE platform_core_app CONNECTION LIMIT 80");
        script("../feature-flags/src/main/resources/ops/check-runtime-grants.sql", "runtime_role=flags_app");
        script("src/main/resources/ops/check-runtime-grants.sql", "runtime_role=platform_core_app");
        Flyway.configure().dataSource(source("domain_db", POSTGRES.getUsername()))
                .locations("classpath:zangar-global/db/migration/domain").load().migrate();
        admin("domain_db", "CREATE TABLE item_copy (id text PRIMARY KEY, label text NOT NULL)");
    }

    /** Runs a repository SQL script with psql as the migration owner, the way the deployment does. */
    private static void script(String path, String... variables) {
        String target = "/tmp/" + Path.of(path).toAbsolutePath().toString().replaceAll("[^a-z0-9.]", "_");
        POSTGRES.copyFileToContainer(MountableFile.forHostPath(Path.of(path)), target);
        List<String> command = new java.util.ArrayList<>(List.of("psql", "-v", "ON_ERROR_STOP=1", "-U",
                "platform_migrator", "-d", "platform_db"));
        for (String variable : variables) {
            command.add("-v");
            command.add(variable);
        }
        command.add("-f");
        command.add(target);
        try {
            var result = POSTGRES.execInContainer(command.toArray(String[]::new));
            if (result.getExitCode() != 0) {
                throw new IllegalStateException(path + ": " + result.getStderr());
            }
        } catch (IOException | InterruptedException e) {
            throw new IllegalStateException(e);
        }
    }

    static PGSimpleDataSource source(String database, String user) {
        PGSimpleDataSource dataSource = new PGSimpleDataSource();
        dataSource.setUrl(url(database));
        dataSource.setUser(user);
        dataSource.setPassword(user.equals(POSTGRES.getUsername()) ? POSTGRES.getPassword() : PASSWORD);
        return dataSource;
    }

    static String url(String database) {
        return "jdbc:postgresql://" + POSTGRES.getHost() + ":" + POSTGRES.getMappedPort(5432) + "/" + database;
    }

    static void admin(String database, String sql) {
        new JdbcTemplate(source(database, POSTGRES.getUsername())).execute(sql);
    }

    static String serviceToken(String client) {
        return token("zangar-platform-core", client, List.of());
    }

    /** A Control operator's token carries the API audience and the Control one. */
    static String controlToken(String client, List<String> roles) {
        return token(List.of("zangar-api", "zangar-control-api"), client, roles);
    }

    static String token(String audience, String client, List<String> roles) {
        return token(List.of(audience), client, roles);
    }

    private static String token(List<String> audience, String client, List<String> roles) {
        Date now = new Date();
        SignedJWT jwt = new SignedJWT(new JWSHeader.Builder(JWSAlgorithm.RS256).keyID("test").build(),
                new JWTClaimsSet.Builder().issuer(ISSUER).subject("subject-" + client).audience(audience)
                        .claim("azp", client).claim("roles", roles).issueTime(now)
                        .expirationTime(new Date(now.getTime() + 300_000)).build());
        try {
            jwt.sign(new RSASSASigner(KEY));
        } catch (JOSEException e) {
            throw new IllegalStateException(e);
        }
        return jwt.serialize();
    }
}
