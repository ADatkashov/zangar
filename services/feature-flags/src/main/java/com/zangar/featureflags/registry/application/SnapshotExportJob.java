package com.zangar.featureflags.registry.application;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;

/** One-shot job (profile {@code registry-export}): writes one domain's signed snapshot for the router to read. */
@Configuration
@Profile("registry-export")
public class SnapshotExportJob {
    @Bean
    ApplicationRunner exportSnapshot(ShardRegistryService registry,
                                     @Value("${zangar.registry.export.domain}") String domain,
                                     @Value("${zangar.registry.export.signing-key}") String signingKey,
                                     @Value("${zangar.registry.export.file}") Path file,
                                     @Value("${zangar.registry.export.ttl}") Duration ttl) {
        return args -> write(file, registry.signedSnapshot(domain, signingKey, ttl));
    }

    /** Readers see the previous document or the new one, never a half written file. */
    private static void write(Path file, String document) throws IOException {
        Path target = file.toAbsolutePath();
        Path temporary = Files.createTempFile(target.getParent(), "snapshot", ".tmp");
        try {
            Files.writeString(temporary, document);
            Files.move(temporary, target, StandardCopyOption.ATOMIC_MOVE, StandardCopyOption.REPLACE_EXISTING);
        } finally {
            Files.deleteIfExists(temporary);
        }
    }
}
