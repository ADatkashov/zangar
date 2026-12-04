package com.zangar.homeservices.security;

import static org.junit.jupiter.api.Assertions.assertDoesNotThrow;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.nimbusds.jose.JOSEObjectType;
import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jose.crypto.RSASSASigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.PlainJWT;
import com.nimbusds.jwt.SignedJWT;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.interfaces.RSAPublicKey;
import java.time.Instant;
import java.util.Date;
import java.util.List;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.Test;
import org.springframework.security.oauth2.jwt.BadJwtException;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.NimbusJwtDecoder;
import org.springframework.security.oauth2.jose.jws.SignatureAlgorithm;

/** Negative/positive JWT contract tests with real signatures (no Spring context, no mocks of the validator chain). */
class JwtValidationTest {
    static final String ISS = "https://id.example/realms/zangar-test";
    static KeyPair good, other;
    static JwtDecoder decoder, clientRestricted;

    @BeforeAll static void keys() throws Exception {
        KeyPairGenerator g = KeyPairGenerator.getInstance("RSA");
        g.initialize(2048);
        good = g.generateKeyPair();
        other = g.generateKeyPair();
        decoder = decoderFor(List.of());
        clientRestricted = decoderFor(List.of("zangar-control"));
    }

    static JwtDecoder decoderFor(List<String> clients) {
        NimbusJwtDecoder d = NimbusJwtDecoder.withPublicKey((RSAPublicKey) good.getPublic()).signatureAlgorithm(SignatureAlgorithm.RS256).build();
        d.setJwtValidator(SecurityConfig.validator(ISS, "zangar-api", clients));
        return d;
    }

    static JWTClaimsSet.Builder claims() {
        return new JWTClaimsSet.Builder().issuer(ISS).subject("user-1").audience("zangar-api").claim("azp", "zangar-client")
                .issueTime(Date.from(Instant.now())).expirationTime(Date.from(Instant.now().plusSeconds(300)));
    }

    static String sign(JWTClaimsSet c, KeyPair kp) throws Exception {
        SignedJWT jwt = new SignedJWT(new JWSHeader.Builder(JWSAlgorithm.RS256).type(JOSEObjectType.JWT).build(), c);
        jwt.sign(new RSASSASigner(kp.getPrivate()));
        return jwt.serialize();
    }

    @Test void validTokenIsAccepted() throws Exception {
        assertDoesNotThrow(() -> decoder.decode(sign(claims().build(), good)));
    }
    @Test void invalidSignatureIsRejected() throws Exception {
        assertThrows(BadJwtException.class, () -> decoder.decode(sign(claims().build(), other)));
    }
    @Test void tamperedPayloadIsRejected() throws Exception {
        String[] p = sign(claims().build(), good).split("\\.");
        String forged = java.util.Base64.getUrlEncoder().withoutPadding().encodeToString(
                claims().subject("admin").build().toString().getBytes());
        assertThrows(BadJwtException.class, () -> decoder.decode(p[0] + "." + forged + "." + p[2]));
    }
    @Test void invalidIssuerIsRejected() throws Exception {
        assertThrows(BadJwtException.class, () -> decoder.decode(sign(claims().issuer("https://evil.example").build(), good)));
    }
    @Test void invalidAudienceIsRejected() throws Exception {
        assertThrows(BadJwtException.class, () -> decoder.decode(sign(claims().audience("other-api").build(), good)));
    }
    @Test void idTokenWithoutApiAudienceIsRejected() throws Exception {
        assertThrows(BadJwtException.class, () -> decoder.decode(sign(claims().audience("zangar-client").build(), good)));
    }
    @Test void expiredTokenIsRejected() throws Exception {
        assertThrows(BadJwtException.class, () -> decoder.decode(sign(
                claims().expirationTime(Date.from(Instant.now().minusSeconds(120))).build(), good)));
    }
    @Test void notYetValidTokenIsRejected() throws Exception {
        assertThrows(BadJwtException.class, () -> decoder.decode(sign(
                claims().notBeforeTime(Date.from(Instant.now().plusSeconds(600))).build(), good)));
    }
    @Test void missingSubjectIsRejected() throws Exception {
        assertThrows(BadJwtException.class, () -> decoder.decode(sign(
                new JWTClaimsSet.Builder().issuer(ISS).audience("zangar-api").expirationTime(Date.from(Instant.now().plusSeconds(300))).build(), good)));
    }
    @Test void algorithmNoneIsRejected() {
        String none = new PlainJWT(claims().build()).serialize();
        assertThrows(BadJwtException.class, () -> decoder.decode(none));
    }
    @Test void hmacSignedWithPublicKeyBytesIsRejected() throws Exception {
        byte[] secret = good.getPublic().getEncoded();
        SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS256), claims().build());
        jwt.sign(new MACSigner(java.util.Arrays.copyOf(secret, 64)));
        assertThrows(BadJwtException.class, () -> decoder.decode(jwt.serialize()));
    }
    @Test void clientIdentityIsEnforcedWhenConfigured() throws Exception {
        assertThrows(BadJwtException.class, () -> clientRestricted.decode(sign(claims().build(), good))); // azp=zangar-client
        assertDoesNotThrow(() -> clientRestricted.decode(sign(claims().claim("azp", "zangar-control").build(), good)));
    }
}
