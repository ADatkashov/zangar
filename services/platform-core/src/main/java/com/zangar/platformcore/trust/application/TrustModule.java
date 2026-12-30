package com.zangar.platformcore.trust.application;

import com.zangar.globaldata.Envelope;
import com.zangar.globaldata.hub.InboundHandler;
import com.zangar.platformcore.trust.infrastructure.AuditRepository;
import java.util.Arrays;
import java.util.Set;
import java.util.function.Consumer;
import java.util.stream.Collectors;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.scheduling.annotation.EnableScheduling;

/** Central Security &amp; Trust (ADR-025, decision 6). Off unless switched on. */
@Configuration
@EnableScheduling
@ConditionalOnProperty(name = "zangar.core.trust.enabled", havingValue = "true")
public class TrustModule {
    private static final Set<String> DOMAINS = Set.of("home", "beauty");

    @Bean
    InboundHandler securityEventRecorded(AuditRepository audit) {
        AuditIngest ingest = new AuditIngest(audit);
        return fact("trust.security_event.recorded", ingest::record);
    }

    @Bean
    InboundHandler trustSubjectErased(AuditRepository audit) {
        AuditIngest ingest = new AuditIngest(audit);
        return fact("trust.subject.erased", ingest::erase);
    }

    /**
     * Operator accounts live in the domains until the identity module owns them; until then the readers are listed by
     * Identity subject. Replace this bean to take them from a directory.
     */
    @Bean
    SecurityReaders securityReaders(@Value("${zangar.core.trust.readers:}") String readers) {
        Set<String> subjects = Arrays.stream(readers.split(",")).map(String::trim).filter(s -> !s.isEmpty())
                .collect(Collectors.toUnmodifiableSet());
        return subjects::contains;
    }

    private static InboundHandler fact(String type, Consumer<Envelope> apply) {
        return new InboundHandler() {
            @Override
            public String type() {
                return type;
            }

            @Override
            public Ordering ordering() {
                return Ordering.FACT;
            }

            @Override
            public Set<String> sources() {
                return DOMAINS;
            }

            @Override
            public void handle(Envelope event) {
                apply.accept(event);
            }
        };
    }
}
