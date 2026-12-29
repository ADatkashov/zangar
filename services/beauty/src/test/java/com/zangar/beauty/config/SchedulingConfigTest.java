package com.zangar.beauty.config;

import static org.assertj.core.api.Assertions.assertThat;

import java.nio.charset.StandardCharsets;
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
}
