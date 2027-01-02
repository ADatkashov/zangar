package com.zangar.platformcore.security;

import java.time.Duration;
import org.springframework.http.client.SimpleClientHttpRequestFactory;
import org.springframework.web.client.RestOperations;
import org.springframework.web.client.RestTemplate;

/** HTTP client for the signing keys. The default one has no timeouts, so a silent identity endpoint would hold request threads. */
final class KeyClient {
    private KeyClient() {}

    static RestOperations bounded() {
        var factory = new SimpleClientHttpRequestFactory();
        factory.setConnectTimeout(Duration.ofSeconds(5));
        factory.setReadTimeout(Duration.ofSeconds(5));
        return new RestTemplate(factory);
    }
}
