package com.zangar.control;

import java.net.URI;
import org.springframework.context.annotation.Profile;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.http.HttpStatus;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.oauth2.client.registration.*;
import org.springframework.security.oauth2.client.web.*;
import org.springframework.security.oauth2.core.AuthorizationGrantType;
import org.springframework.security.oauth2.core.ClientAuthenticationMethod;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.HttpStatusEntryPoint;
import org.springframework.security.web.authentication.logout.HttpStatusReturningLogoutSuccessHandler;

@SpringBootApplication
public class ControlWeb {
    public static void main(String[] args) { SpringApplication.run(ControlWeb.class, args); }

    static String https(String value, boolean originOnly) {
        URI u = URI.create(value);
        if (!"https".equals(u.getScheme()) || u.getHost() == null || u.getUserInfo() != null
                || u.getQuery() != null || u.getFragment() != null || value.endsWith("/")
                || (originOnly && !u.getPath().isEmpty())) {
            throw new IllegalArgumentException("Expected an HTTPS endpoint without a trailing slash");
        }
        return value;
    }

    @Profile("!setup")
    @Bean ClientRegistrationRepository registrations(@Value("${control.issuer}") String issuer,
            @Value("${control.origin}") String origin, @Value("${control.secret}") String secret) {
        if (secret.isBlank()) throw new IllegalArgumentException("Missing confidential client configuration");
        String oidc = https(issuer, false) + "/protocol/openid-connect";
        return new InMemoryClientRegistrationRepository(ClientRegistration.withRegistrationId("control")
                .clientId(ControlAccess.CLIENT_ID).clientSecret(secret)
                .clientAuthenticationMethod(ClientAuthenticationMethod.CLIENT_SECRET_BASIC)
                .authorizationGrantType(AuthorizationGrantType.AUTHORIZATION_CODE)
                .redirectUri(https(origin, true) + "/login/oauth2/code/control")
                .scope("openid").issuerUri(issuer).authorizationUri(oidc + "/auth")
                .tokenUri(oidc + "/token").jwkSetUri(oidc + "/certs").userNameAttributeName("sub")
                .clientSettings(ClientRegistration.ClientSettings.builder().requireProofKey(true).build())
                .build());
    }

    @Profile("!setup")
    @Bean OAuth2AuthorizedClientRepository clients() {
        return new HttpSessionOAuth2AuthorizedClientRepository();
    }

    @Profile("!setup")
    @Bean SecurityFilterChain security(HttpSecurity http, OAuth2AuthorizedClientRepository clients,
            org.springframework.security.oauth2.jwt.JwtDecoder decoder) throws Exception {
        return http.headers(h -> h
                // TLS ends at the hosting edge, so the request looks insecure here: send HSTS always.
                .httpStrictTransportSecurity(s -> s.requestMatcher(request -> true))
                .referrerPolicy(r -> r.policy(
                        org.springframework.security.web.header.writers.ReferrerPolicyHeaderWriter.ReferrerPolicy.NO_REFERRER)))
            .authorizeHttpRequests(a -> a
                .requestMatchers(org.springframework.http.HttpMethod.GET, "/actuator/prometheus")
                .access((authentication, context) -> new org.springframework.security.authorization.AuthorizationDecision(
                        ControlAccess.scrapeAllowed(decoder, context.getRequest().getHeader("Authorization"))))
                .requestMatchers("/actuator/**").denyAll()
                .requestMatchers("/api/**", "/beauty/**", "/flags/**", "/control/session", "/ws").authenticated()
                .anyRequest().permitAll())
            .requestCache(c -> c.disable())
            .exceptionHandling(e -> e.authenticationEntryPoint(new HttpStatusEntryPoint(HttpStatus.UNAUTHORIZED)))
            .oauth2Login(l -> l.authorizedClientRepository(clients).defaultSuccessUrl("/", true)
                    .failureHandler((req, res, error) -> res.sendRedirect("/?login=failed")))
            .oauth2Client(c -> c.authorizedClientRepository(clients))
            .logout(l -> l.logoutSuccessHandler(new HttpStatusReturningLogoutSuccessHandler(HttpStatus.NO_CONTENT)))
            .build();
    }
}
