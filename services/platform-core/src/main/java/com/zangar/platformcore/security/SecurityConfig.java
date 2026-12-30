package com.zangar.platformcore.security;

import com.zangar.platformcore.web.ApiError;
import jakarta.servlet.http.HttpServletResponse;
import java.util.Collection;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.core.annotation.Order;
import org.springframework.http.MediaType;
import org.springframework.security.authorization.AuthorizationDecision;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2Error;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidatorResult;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.web.SecurityFilterChain;
import tools.jackson.databind.ObjectMapper;

/**
 * Deny by default, stateless. Two audiences that cannot stand in for each other: {@code /internal/**} takes service
 * tokens of the configured clients; {@code /api/**} takes user tokens, and {@code /api/v1/control/**} additionally the
 * control audience. Modules add controllers under these paths and authorize the resource themselves.
 */
@Configuration
@ConditionalOnWebApplication
public class SecurityConfig {
    static final String CONTROL_AUDIENCE = "zangar-control-api";

    @Bean
    @Order(1)
    SecurityFilterChain services(HttpSecurity http, ObjectMapper mapper, ServiceClients clients,
            @Value("${zangar.security.jwk-set-uri}") String jwkSetUri,
            @Value("${zangar.security.issuer}") String issuer,
            @Value("${zangar.core.service-audience}") String audience) throws Exception {
        http.securityMatcher("/internal/**");
        stateless(http, mapper, decoder(jwkSetUri, issuer, audience));
        http.authorizeHttpRequests(a -> a.anyRequest().access((auth, context) -> new AuthorizationDecision(
                auth.get().getPrincipal() instanceof Jwt token && clients.domainOf(token).isPresent())));
        return http.build();
    }

    @Bean
    @Order(2)
    SecurityFilterChain users(HttpSecurity http, ObjectMapper mapper, JwtDecoder userTokens) throws Exception {
        stateless(http, mapper, userTokens);
        http.authorizeHttpRequests(a -> {
            a.requestMatchers("/actuator/health", "/actuator/health/**").permitAll();
            a.requestMatchers("/actuator/prometheus", "/actuator/prometheus/").hasRole("metrics-reader");
            a.requestMatchers("/api/v1/control/**")
                    .access((auth, context) -> new AuthorizationDecision(hasAudience(auth.get(), CONTROL_AUDIENCE)));
            a.requestMatchers("/api/**").authenticated();
            a.anyRequest().denyAll();
        });
        return http.build();
    }

    @Bean
    JwtDecoder userTokens(@Value("${zangar.security.jwk-set-uri}") String jwkSetUri,
            @Value("${zangar.security.issuer}") String issuer,
            @Value("${zangar.security.audience}") String audience) {
        return decoder(jwkSetUri, issuer, audience);
    }

    private static boolean hasAudience(Authentication auth, String audience) {
        return auth != null && auth.getPrincipal() instanceof Jwt token && token.getAudience() != null
                && token.getAudience().contains(audience);
    }

    private static void stateless(HttpSecurity http, ObjectMapper mapper, JwtDecoder decoder) throws Exception {
        http.csrf(csrf -> csrf.disable())
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .oauth2ResourceServer(o -> o.jwt(jwt -> jwt.decoder(decoder).jwtAuthenticationConverter(converter()))
                        .authenticationEntryPoint((req, res, ex) -> unauthorized(mapper, res))
                        .accessDeniedHandler((req, res, ex) -> forbidden(mapper, res)))
                .exceptionHandling(e -> e
                        .authenticationEntryPoint((req, res, ex) -> unauthorized(mapper, res))
                        .accessDeniedHandler((req, res, ex) -> forbidden(mapper, res)));
    }

    /** The shared token contract: RS256, issuer, expiry, the required audience and a subject. */
    private static JwtDecoder decoder(String jwkSetUri, String issuer, String audience) {
        NimbusJwtDecoder decoder = NimbusJwtDecoder.withJwkSetUri(jwkSetUri)
                .jwsAlgorithm(SignatureAlgorithm.RS256).restOperations(KeyClient.bounded()).build();
        OAuth2TokenValidator<Jwt> claims = token -> token.getAudience() != null
                && token.getAudience().contains(audience) && token.getSubject() != null
                && !token.getSubject().isBlank() ? OAuth2TokenValidatorResult.success()
                : OAuth2TokenValidatorResult.failure(new OAuth2Error("invalid_token", "Token is not for this API",
                        null));
        decoder.setJwtValidator(new DelegatingOAuth2TokenValidator<>(
                JwtValidators.createDefaultWithIssuer(issuer), claims));
        return decoder;
    }

    private static JwtAuthenticationConverter converter() {
        JwtAuthenticationConverter converter = new JwtAuthenticationConverter();
        converter.setJwtGrantedAuthoritiesConverter(SecurityConfig::roles);
        return converter;
    }

    private static Collection<GrantedAuthority> roles(Jwt token) {
        List<String> roles = token.getClaimAsStringList("roles");
        return roles == null ? List.of()
                : roles.stream().<GrantedAuthority>map(r -> new SimpleGrantedAuthority("ROLE_" + r)).toList();
    }

    private static void unauthorized(ObjectMapper mapper, HttpServletResponse res) throws java.io.IOException {
        write(mapper, res, 401, "unauthorized", "Authentication required");
    }

    private static void forbidden(ObjectMapper mapper, HttpServletResponse res) throws java.io.IOException {
        write(mapper, res, 403, "forbidden", "Access denied");
    }

    private static void write(ObjectMapper mapper, HttpServletResponse res, int status, String code, String message)
            throws java.io.IOException {
        res.setStatus(status);
        res.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(res.getOutputStream(), ApiError.of(code, message));
    }
}
