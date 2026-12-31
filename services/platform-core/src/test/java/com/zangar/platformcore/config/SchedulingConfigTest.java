package com.zangar.platformcore.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;
import org.springframework.core.io.ClassPathResource;
import org.springframework.scheduling.annotation.ScheduledAnnotationBeanPostProcessor;

class SchedulingConfigTest {
    private final ApplicationContextRunner context = new ApplicationContextRunner()
            .withUserConfiguration(SchedulingConfig.class);

    @Test
    void jobsRunByDefaultAndNotInTheMigrationJob() throws Exception {
        context.run(c -> assertThat(c).hasSingleBean(ScheduledAnnotationBeanPostProcessor.class));
        context.withPropertyValues("zangar.scheduling.enabled=false")
                .run(c -> assertThat(c).doesNotHaveBean(ScheduledAnnotationBeanPostProcessor.class));
        String migrate = new ClassPathResource("application-migrate.yml").getContentAsString(StandardCharsets.UTF_8);
        assertThat(migrate).contains("  scheduling:\n    enabled: false\n");
    }

    /** A second switch anywhere else would leave the migration job running for ever. */
    @Test
    void schedulingIsEnabledInOnePlaceOnly() throws IOException {
        try (var sources = Files.walk(Path.of("src/main/java"))) {
            assertThat(sources.filter(p -> p.toString().endsWith(".java")).filter(SchedulingConfigTest::enablesScheduling)
                    .map(p -> p.getFileName().toString())).containsExactly("SchedulingConfig.java");
        }
    }

    private static boolean enablesScheduling(Path source) {
        try {
            return Files.readAllLines(source).contains("@EnableScheduling");
        } catch (IOException e) {
            throw new java.io.UncheckedIOException(e);
        }
    }
}
