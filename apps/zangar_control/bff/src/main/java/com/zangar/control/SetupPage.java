package com.zangar.control;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Profile;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.HttpStatusEntryPoint;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/** Public Flutter assets only. The OAuth client and API gateway are absent in this profile. */
@Profile("setup")
@RestController
class SetupPage {
    @Bean
    SecurityFilterChain setupSecurity(HttpSecurity http, @Value("${control.media-origins}") String media,
            @Value("${control.map-origins}") String maps) throws Exception {
        return http.headers(h -> SecurityHeaders.apply(h, SecurityHeaders.contentSecurityPolicy(media, maps)))
            .authorizeHttpRequests(a -> a
                .requestMatchers("/actuator/**", "/api/**", "/beauty/**", "/flags/**", "/control/**", "/login/**").denyAll()
                .anyRequest().permitAll())
            .requestCache(c -> c.disable())
            .exceptionHandling(e -> e.authenticationEntryPoint(new HttpStatusEntryPoint(HttpStatus.UNAUTHORIZED)))
            .build();
    }

    @GetMapping(value = "/oauth2/authorization/control", produces = MediaType.TEXT_HTML_VALUE)
    ResponseEntity<String> unavailable() {
        return ResponseEntity.status(HttpStatus.SERVICE_UNAVAILABLE).body("""
            <!doctype html><html lang="ru"><meta charset="utf-8"><meta name="viewport" content="width=device-width">
            <title>ZANGAR Control</title><main style="font:18px system-ui;max-width:38rem;margin:10vh auto;padding:1rem">
            <h1>ZANGAR Control</h1>
            <p>Вход временно недоступен. Ожидается подключение Keycloak.</p>
            <p lang="kk">Кіру уақытша қолжетімсіз. Keycloak қосылымы күтілуде.</p>
            <p lang="en">Sign-in is temporarily unavailable pending Keycloak setup.</p>
            <a href="/">ZANGAR Control</a></main></html>
            """);
    }
}
