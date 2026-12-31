package com.zangar.homeservices.security;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.web.RequestAction;
import org.springframework.security.web.access.AccessDeniedHandler;
import com.zangar.homeservices.onboarding.application.BusinessEntitlements;
import com.zangar.homeservices.web.ApiError;
import jakarta.servlet.http.HttpServletResponse;
import java.util.Collection;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.MediaType;
import org.springframework.security.authorization.AuthorizationDecision;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2Error;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidatorResult;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.web.SecurityFilterChain;
import tools.jackson.databind.ObjectMapper;

/** Deny-by-default, stateless resource server with local JWT validation (OIDC JWKS). */
@Configuration
@org.springframework.boot.autoconfigure.condition.ConditionalOnWebApplication
@EnableMethodSecurity
public class SecurityConfig {
    static final String CONTROL_AUDIENCE = "zangar-control-api";

    static boolean hasAudience(org.springframework.security.core.Authentication auth, String audience) {
        return auth != null && auth.getPrincipal() instanceof Jwt jwt && jwt.getAudience() != null && jwt.getAudience().contains(audience);
    }

    @Bean
    SecurityFilterChain chain(HttpSecurity http, ObjectMapper mapper, BusinessEntitlements entitlements,
                              @Value("${zangar.security.api-docs-public:true}") boolean apiDocsPublic, SecurityEvents events) throws Exception {
        AccessDeniedHandler forbidden = (req, res, ex) -> {
            events.record(new SecurityEvents.Event(SecurityEvents.Type.ACCESS_DENIED, null, RequestAction.of(req), null, null, "forbidden", null));
            write(mapper, res, 403, "forbidden", "Access denied");
        };
        http.csrf(c -> c.disable())
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(a -> {
                a.requestMatchers("/actuator/health", "/actuator/health/**").permitAll();
                // OpenAPI docs are public on DEV (deploy verification reads them); PROD must set
                // ZANGAR_API_DOCS_PUBLIC=false so the schema is authenticated-only (audit P2-7).
                a.requestMatchers("/actuator/prometheus", "/actuator/prometheus/").hasRole("metrics-reader");
                a.requestMatchers("/actuator/**").denyAll();
                if (apiDocsPublic) a.requestMatchers("/v3/api-docs", "/v3/api-docs/**").permitAll();
                a
                // Guest mode: public catalog reads are anonymous (GET only). A valid consumer token still
                // personalizes them (favourite flags, profile city); personal endpoints stay authenticated.
                .requestMatchers(org.springframework.http.HttpMethod.GET,
                        "/api/v1/me/home", "/api/v1/me/home/sections/*", "/api/v1/me/catalog/**", "/api/v1/me/geo/**",
                        "/api/v1/services", "/api/v1/services/*", "/api/v1/categories", "/api/v1/verticals").permitAll()
                // Marketing deep links: resolved and counted before anyone has signed in; no personal data.
                .requestMatchers(org.springframework.http.HttpMethod.GET, "/api/v1/links/*").permitAll()
                .requestMatchers(org.springframework.http.HttpMethod.POST, "/api/v1/links/*/events").permitAll()
                // The landing page of a link and the app association files: a browser or the OS asks, never signed in.
                .requestMatchers(org.springframework.http.HttpMethod.GET, "/l/*",
                        "/.well-known/assetlinks.json", "/.well-known/apple-app-site-association").permitAll()
                .requestMatchers(org.springframework.http.HttpMethod.HEAD, "/l/*",
                        "/.well-known/assetlinks.json", "/.well-known/apple-app-site-association").permitAll()
                // Signed PSP webhooks: no JWT exists for a provider callback; HMAC verification inside
                // the handler is the authentication. Permitted for this path only.
                .requestMatchers("/api/v1/payments/webhooks/**").permitAll()
                // Realtime handshake: browsers cannot send a header on it, so the token is checked on the STOMP
                // CONNECT frame; a socket that does not sign in is closed (ADR-021).
                .requestMatchers(org.springframework.http.HttpMethod.GET, "/ws").permitAll()
                // Control API (ADR-008): the audience `zangar-control-api` is required IN ADDITION to the role `control`
                // (@PreAuthorize on each endpoint). A token that only carries `zangar-api` never reaches a control endpoint.
                .requestMatchers("/api/v1/control/**").access((auth, ctx) -> new AuthorizationDecision(hasAudience(auth.get(), CONTROL_AUDIENCE)))
                .anyRequest().authenticated();
            })
            .oauth2ResourceServer(o -> o.jwt(j -> j.jwtAuthenticationConverter(converter(entitlements)))
                .authenticationEntryPoint((req, res, ex) -> write(mapper, res, 401, "unauthorized", "Authentication required"))
                .accessDeniedHandler(forbidden))
            .exceptionHandling(e -> e
                .authenticationEntryPoint((req, res, ex) -> write(mapper, res, 401, "unauthorized", "Authentication required"))
                .accessDeniedHandler(forbidden));
        return http.build();
    }

    @Bean
    JwtDecoder jwtDecoder(@Value("${zangar.security.jwk-set-uri}") String jwkSetUri,
                          @Value("${zangar.security.issuer}") String issuer,
                          @Value("${zangar.security.audience}") String audience,
                          @Value("${zangar.security.allowed-clients:}") List<String> allowedClients) {
        // Only RS256 is accepted (Nimbus default for JWK-set decoders); "none" and HMAC tokens are rejected.
        NimbusJwtDecoder decoder = NimbusJwtDecoder.withJwkSetUri(jwkSetUri)
                .jwsAlgorithm(org.springframework.security.oauth2.jose.jws.SignatureAlgorithm.RS256)
                .restOperations(KeyClient.bounded()).build();
        decoder.setJwtValidator(validator(issuer, audience, allowedClients));
        return decoder;
    }

    /**
     * Shared token contract (platform/identity/contract): signature is checked by the decoder; this validator adds
     * expiry/not-before + issuer (defaults), required audience, non-blank subject and, when configured, the calling
     * client (azp). ID tokens are not access tokens: they carry no `zangar-api` audience and are refused.
     */
    static OAuth2TokenValidator<Jwt> validator(String issuer, String audience, List<String> allowedClients) {
        OAuth2TokenValidator<Jwt> audienceValidator = token -> token.getAudience() != null && token.getAudience().contains(audience)
                ? OAuth2TokenValidatorResult.success()
                : failure("Required audience is missing");
        OAuth2TokenValidator<Jwt> subject = token -> token.getSubject() != null && !token.getSubject().isBlank()
                ? OAuth2TokenValidatorResult.success()
                : failure("Subject is missing");
        List<String> clients = allowedClients == null ? List.of() : allowedClients.stream().filter(c -> !c.isBlank()).toList();
        OAuth2TokenValidator<Jwt> client = token -> clients.isEmpty() || clients.contains(token.getClaimAsString("azp"))
                ? OAuth2TokenValidatorResult.success()
                : failure("Client is not allowed for this API");
        return new DelegatingOAuth2TokenValidator<>(JwtValidators.createDefaultWithIssuer(issuer), audienceValidator, subject, client);
    }

    private static OAuth2TokenValidatorResult failure(String message) {
        return OAuth2TokenValidatorResult.failure(new OAuth2Error("invalid_token", message, null));
    }

    /** Also used by the realtime channel, so a socket gets exactly the authorities a REST call would. */
    public static JwtAuthenticationConverter converter(BusinessEntitlements entitlements) {
        JwtAuthenticationConverter c = new JwtAuthenticationConverter();
        c.setJwtGrantedAuthoritiesConverter(jwt -> {
            Collection<GrantedAuthority> authorities = roles(jwt);
            if (!BusinessEntitlements.BUSINESS_CLIENT.equals(jwt.getClaimAsString("azp"))) return authorities;
            var granted = new java.util.ArrayList<>(authorities);
            granted.add(new SimpleGrantedAuthority("ROLE_business_applicant"));
            var business = new SimpleGrantedAuthority("ROLE_business");
            if (!authorities.contains(business) && entitlements.active(jwt.getSubject())) granted.add(business);
            return granted;
        });
        return c;
    }

    /** Maps the "roles" claim to ROLE_* authorities. Provider-specific mapping belongs to the owning service. */
    private static Collection<GrantedAuthority> roles(Jwt jwt) {
        List<String> roles = jwt.getClaimAsStringList("roles");
        if (roles == null) return List.of();
        return roles.stream().filter(role -> !"business_applicant".equals(role)).<GrantedAuthority>map(r -> new SimpleGrantedAuthority("ROLE_" + r)).toList();
    }

    private static void write(ObjectMapper mapper, HttpServletResponse res, int status, String code, String msg)
            throws java.io.IOException {
        res.setStatus(status);
        res.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(res.getOutputStream(), ApiError.of(code, msg));
    }
}
