package com.zangar.beauty.clientcontact.infrastructure;

import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Objects;
import java.util.Optional;
import java.util.stream.Collectors;
import java.util.stream.Stream;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/** OpenID Connect UserInfo of the configured issuer. Nothing it returns is ever logged. */
@Component
public class UserInfoClient {
    private static final Logger log = LoggerFactory.getLogger(UserInfoClient.class);
    private static final Duration TIMEOUT = Duration.ofSeconds(2);

    private final HttpClient http = HttpClient.newBuilder().connectTimeout(TIMEOUT).build();
    private final ObjectMapper mapper;
    private final String url;

    public record UserInfo(String subject, String name, String verifiedPhone) {
        @Override
        public String toString() {
            return "UserInfo";
        }
    }

    UserInfoClient(@Value("${zangar.client-contact.userinfo-url:}") String url,
                   @Value("${zangar.security.issuer:}") String issuer, ObjectMapper mapper) {
        this.mapper = mapper;
        this.url = !url.isBlank() ? url : issuer.isBlank() ? "" : issuer + "/protocol/openid-connect/userinfo";
    }

    public Optional<UserInfo> fetch(String bearerToken) {
        if (url.isBlank()) return Optional.empty();
        try {
            HttpRequest request = HttpRequest.newBuilder(URI.create(url)).timeout(TIMEOUT)
                    .header("Authorization", "Bearer " + bearerToken).GET().build();
            HttpResponse<String> response = http.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) {
                log.warn("userinfo answered {}", response.statusCode());
                return Optional.empty();
            }
            JsonNode body = mapper.readTree(response.body());
            String name = Stream.of(text(body, "given_name"), text(body, "family_name"))
                    .filter(Objects::nonNull).collect(Collectors.joining(" "));
            boolean verified = body.path("phone_number_verified").asBoolean(false);
            return Optional.of(new UserInfo(text(body, "sub"), name, verified ? text(body, "phone_number") : null));
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return Optional.empty();
        } catch (java.io.IOException | RuntimeException e) {
            log.warn("userinfo unavailable: {}", e.getClass().getSimpleName());
            return Optional.empty();
        }
    }

    private static String text(JsonNode body, String field) {
        JsonNode value = body.path(field);
        return value.isString() ? value.asString() : null;
    }
}
