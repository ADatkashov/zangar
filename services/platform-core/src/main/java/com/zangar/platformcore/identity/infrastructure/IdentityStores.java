package com.zangar.platformcore.identity.infrastructure;

import com.zangar.globaldata.hub.StateStreams;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.jdbc.core.JdbcTemplate;

/** The identity module's tables; present only while the module is switched on. */
@Configuration
@ConditionalOnProperty(name = "zangar.core.identity.enabled", havingValue = "true")
public class IdentityStores {
    @Bean
    RecordStore identityRecords(JdbcTemplate jdbc) {
        return new RecordStore(jdbc);
    }

    @Bean
    ChoiceStore identityChoices(JdbcTemplate jdbc) {
        return new ChoiceStore(jdbc);
    }

    @Bean
    ErasureStore identityErasureStore(JdbcTemplate jdbc) {
        return new ErasureStore(jdbc);
    }

    @Bean
    PublishedState identityPublishedState(JdbcTemplate jdbc, StateStreams streams) {
        return new PublishedState(jdbc, streams);
    }
}
