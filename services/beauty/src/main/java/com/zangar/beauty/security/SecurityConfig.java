package com.zangar.beauty.security;

import tools.jackson.databind.ObjectMapper;
import com.zangar.beauty.web.ApiError;
import jakarta.servlet.http.HttpServletResponse;
import java.util.Collection;
import java.util.List;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.http.MediaType;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.authorization.AuthorizationDecision;
import org.springframework.security.core.GrantedAuthority;
import org.springframework.security.core.authority.SimpleGrantedAuthority;
import org.springframework.security.oauth2.core.DelegatingOAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2Error;
import org.springframework.security.oauth2.core.OAuth2TokenValidator;
import org.springframework.security.oauth2.core.OAuth2TokenValidatorResult;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtValidators;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.web.SecurityFilterChain;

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
    SecurityFilterChain chain(HttpSecurity http, ObjectMapper mapper,
                              @Value("${zangar.security.api-docs-public:true}") boolean apiDocsPublic,
                              org.springframework.beans.factory.ObjectProvider<SalonMembership> salons) throws Exception {
        http.csrf(c -> c.disable())
            .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(a -> {
                a.requestMatchers("/actuator/health", "/actuator/health/**").permitAll();
                a.requestMatchers("/actuator/prometheus", "/actuator/prometheus/").hasRole("metrics-reader");
                a.requestMatchers("/actuator/**").denyAll();
                if (apiDocsPublic) a.requestMatchers("/v3/api-docs", "/v3/api-docs/**").permitAll();
                a.requestMatchers(HttpMethod.GET, "/api/v1/public/**").permitAll();
                a.requestMatchers("/api/v1/control/**")
                    .access((auth, ctx) -> new AuthorizationDecision(hasAudience(auth.get(), CONTROL_AUDIENCE)))
                .anyRequest().authenticated();
            })
            .oauth2ResourceServer(o -> o.jwt(j -> j.jwtAuthenticationConverter(converter(salons)))
                .authenticationEntryPoint((req, res, ex) -> write(mapper, res, 401, "unauthorized", "Authentication required"))
                .accessDeniedHandler((req, res, ex) -> write(mapper, res, 403, "forbidden", "Access denied")))
            .exceptionHandling(e -> e
                .authenticationEntryPoint((req, res, ex) -> write(mapper, res, 401, "unauthorized", "Authentication required"))
                .accessDeniedHandler((req, res, ex) -> write(mapper, res, 403, "forbidden", "Access denied")));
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

    static final String BUSINESS_CLIENT = "zangar-business";

    private static JwtAuthenticationConverter converter(
            org.springframework.beans.factory.ObjectProvider<SalonMembership> salons) {
        JwtAuthenticationConverter c = new JwtAuthenticationConverter();
        c.setJwtGrantedAuthoritiesConverter(jwt -> withSalonRole(jwt, salons));
        return c;
    }

    /** Maps the "roles" claim to ROLE_* authorities. Provider-specific mapping belongs to the owning service. */
    private static Collection<GrantedAuthority> roles(Jwt jwt) {
        List<String> roles = jwt.getClaimAsStringList("roles");
        if (roles == null) return List.of();
        return roles.stream().<GrantedAuthority>map(r -> new SimpleGrantedAuthority("ROLE_" + r)).toList();
    }

    /**
     * Identity does not give a salon owner the {@code business} role, so the Business app's token gets it here while
     * its subject runs an active salon. Each endpoint still resolves the salon from the subject itself.
     */
    private static Collection<GrantedAuthority> withSalonRole(
            Jwt jwt, org.springframework.beans.factory.ObjectProvider<SalonMembership> salons) {
        Collection<GrantedAuthority> granted = roles(jwt);
        GrantedAuthority business = new SimpleGrantedAuthority("ROLE_business");
        if (!BUSINESS_CLIENT.equals(jwt.getClaimAsString("azp")) || granted.contains(business)
                || !salons.getObject().runsSalon(jwt.getSubject())) {
            return granted;
        }
        List<GrantedAuthority> all = new java.util.ArrayList<>(granted);
        all.add(business);
        return all;
    }

    private static void write(ObjectMapper mapper, HttpServletResponse res, int status, String code, String msg)
            throws java.io.IOException {
        res.setStatus(status);
        res.setContentType(MediaType.APPLICATION_JSON_VALUE);
        mapper.writeValue(res.getOutputStream(), ApiError.of(code, msg));
    }
}
