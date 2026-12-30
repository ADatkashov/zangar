package com.zangar.platformcore;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.File;
import java.nio.file.Files;
import java.nio.file.Path;
import java.util.Map;
import java.util.concurrent.TimeUnit;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

/**
 * The one-shot migration job has to end by itself, also when the environment it is given carries the switches of the
 * running service. It is started as its own JVM, as the deployment starts it: a surviving scheduler thread shows only
 * there.
 */
class MigrationJobTest {
    @TempDir
    Path directory;

    @Test
    void theJobExitsWithEverySwitchOn() throws Exception {
        Path log = directory.resolve("migrate.log");
        ProcessBuilder job = new ProcessBuilder(Path.of(System.getProperty("java.home"), "bin", "java").toString(),
                "-cp", System.getProperty("java.class.path"), "com.zangar.platformcore.Application");
        job.redirectErrorStream(true).redirectOutput(new File(log.toString()));
        job.environment().putAll(Map.ofEntries(
                Map.entry("SPRING_PROFILES_ACTIVE", "migrate"),
                Map.entry("OIDC_ISSUER", "https://issuer.test"),
                Map.entry("OIDC_JWK_SET_URI", "http://127.0.0.1:1/jwks"),
                Map.entry("DB_URL", Environment.url("platform_db")),
                Map.entry("DB_USER", "platform_core_app"),
                Map.entry("DB_PASSWORD", Environment.PASSWORD),
                Map.entry("MIGRATION_USER", "platform_migrator"),
                Map.entry("MIGRATION_PASSWORD", Environment.PASSWORD),
                Map.entry("ZANGAR_CORE_REFERENCE_ENABLED", "true"),
                Map.entry("ZANGAR_CORE_CITIES_ENABLED", "true"),
                Map.entry("ZANGAR_CORE_COMPANIES_ENABLED", "true"),
                Map.entry("ZANGAR_CORE_IDENTITY_ENABLED", "true"),
                Map.entry("ZANGAR_CORE_TRUST_ENABLED", "true")));
        Process process = job.start();
        try {
            assertThat(process.waitFor(120, TimeUnit.SECONDS)).as("the job ended by itself").isTrue();
            assertThat(process.exitValue()).as(Files.readString(log)).isZero();
        } finally {
            process.destroyForcibly();
        }
    }
}
