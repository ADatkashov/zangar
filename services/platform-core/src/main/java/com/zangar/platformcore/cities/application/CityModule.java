package com.zangar.platformcore.cities.application;

import com.zangar.platformcore.channel.domain.StreamDefinition;
import com.zangar.platformcore.web.ControlAccess;
import java.util.Set;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;

/** The Global City Registry (ADR-025). Off unless switched on; an empty admin list lets nobody write. */
@Configuration
@ConditionalOnProperty(name = "zangar.core.cities.enabled", havingValue = "true")
public class CityModule {
    @Bean
    StreamDefinition citiesStream() {
        return new StreamDefinition(CityDirectory.STREAM, Set.of("home", "beauty"));
    }

    @Bean
    ControlAccess cityAccess(@Value("${zangar.core.cities.admins:}") String admins) {
        return new ControlAccess(admins);
    }
}
