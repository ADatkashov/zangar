package com.zangar.homeservices.config;

import com.zangar.globaldata.http.ClientCredentialsToken;
import com.zangar.globaldata.http.HttpPlatform;
import com.zangar.globaldata.producer.Outbox;
import java.net.URI;
import java.time.Duration;
import javax.sql.DataSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;

/**
 * This service's side of the global data channel (ADR-025), OFF unless {@code zangar.global.enabled=true}. Without it
 * nothing here exists: the channel tables stay empty.
 */
@Configuration(proxyBeanMethods = false)
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
class GlobalChannelConfiguration {
    private static final Duration TIMEOUT = Duration.ofSeconds(10);

    /** The same data source as the business transactions, which the outbox requires. */
    @Bean
    Outbox globalOutbox(DataSource dataSource) {
        return new Outbox("home", dataSource);
    }

    @Bean
    ClientCredentialsToken platformToken(@Value("${zangar.global.url}") String url,
                                         @Value("${zangar.global.token-url}") String tokenUrl,
                                         @Value("${zangar.global.client-id}") String clientId,
                                         @Value("${zangar.global.client-secret}") String secret) {
        if (url.isBlank() || tokenUrl.isBlank() || clientId.isBlank() || secret.isBlank()) {
            throw new IllegalStateException("zangar.global is enabled but its url or client is not set");
        }
        return new ClientCredentialsToken(URI.create(tokenUrl), clientId, secret, TIMEOUT);
    }

    /** Sends the outbox and reads the streams. */
    @Bean
    HttpPlatform platformCore(@Value("${zangar.global.url}") String url, ClientCredentialsToken platformToken) {
        return new HttpPlatform(URI.create(url), platformToken, TIMEOUT);
    }
}
