package com.zangar.beauty.global.infrastructure;

import com.zangar.beauty.global.domain.ReconciliationApi;
import com.zangar.globaldata.ChangeFeed;
import com.zangar.globaldata.Delivery;
import com.zangar.globaldata.Json;
import com.zangar.globaldata.http.ClientCredentialsToken;
import com.zangar.globaldata.http.HttpPlatform;
import com.zangar.globaldata.producer.Outbox;
import java.io.IOException;
import java.io.UncheckedIOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.List;
import java.util.Map;
import java.util.function.Supplier;
import javax.sql.DataSource;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.Profile;

/**
 * This service's side of the global data channel (ADR-025), OFF unless {@code zangar.global.enabled=true}. Without it
 * nothing here exists and the channel tables stay empty.
 */
@Configuration(proxyBeanMethods = false)
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
class GlobalChannelConfiguration {
    private static final Duration TIMEOUT = Duration.ofSeconds(10);

    /** The same data source as the business transactions, which the outbox requires. */
    @Bean
    Outbox globalOutbox(DataSource dataSource) {
        return new Outbox("beauty", dataSource);
    }

    @Bean
    Supplier<String> globalServiceToken(@Value("${zangar.global.token-url}") String tokenUrl,
                                        @Value("${zangar.global.client-id}") String clientId,
                                        @Value("${zangar.global.client-secret}") String secret) {
        if (tokenUrl.isBlank() || clientId.isBlank() || secret.isBlank()) {
            throw new IllegalStateException("zangar.global is enabled but its client is not set");
        }
        return new ClientCredentialsToken(URI.create(tokenUrl), clientId, secret, TIMEOUT);
    }

    @Bean
    ReconciliationApi platformReconciliation(@Value("${zangar.global.url}") String url,
                                             Supplier<String> globalServiceToken) {
        URI base = URI.create(url);
        HttpClient http = HttpClient.newBuilder().connectTimeout(TIMEOUT).build();
        return new ReconciliationApi() {
            @Override
            public RecordDiff records(RecordPage page) {
                return post("records", page, RecordDiff.class);
            }

            @Override
            public ChoiceDiff choices(List<Held> choices) {
                return post("choices", Map.of("choices", choices), ChoiceDiff.class);
            }

            private <T> T post(String path, Object body, Class<T> type) {
                HttpRequest request = HttpRequest.newBuilder(base.resolve("/internal/v1/identity/reconciliation/" + path))
                        .timeout(TIMEOUT).header("Authorization", "Bearer " + globalServiceToken.get())
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(Json.MAPPER.writeValueAsString(body))).build();
                try {
                    HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
                    if (response.statusCode() != 200) {
                        // The status only: a body is not for logs.
                        throw new IOException("platform answered " + response.statusCode());
                    }
                    return Json.MAPPER.readValue(response.body(), type);
                } catch (IOException e) {
                    throw new UncheckedIOException(e);
                } catch (InterruptedException e) {
                    Thread.currentThread().interrupt();
                    throw new IllegalStateException("interrupted while reconciling");
                }
            }
        };
    }

    /** The platform's two ports, for tests to replace. */
    @Bean
    Delivery.Transport globalTransport(@Value("${zangar.global.url}") String url,
                                       Supplier<String> globalServiceToken) {
        return platform(url, globalServiceToken)::send;
    }

    @Bean
    ChangeFeed.Source globalFeed(@Value("${zangar.global.url}") String url, Supplier<String> globalServiceToken) {
        return platform(url, globalServiceToken)::read;
    }

    private static HttpPlatform platform(String url, Supplier<String> token) {
        if (url.isBlank()) {
            throw new IllegalStateException("zangar.global is enabled but its url is not set");
        }
        return new HttpPlatform(URI.create(url), token, TIMEOUT);
    }
}
