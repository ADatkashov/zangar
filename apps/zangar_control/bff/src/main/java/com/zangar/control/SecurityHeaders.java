package com.zangar.control;

import java.net.URI;
import java.util.Arrays;
import java.util.stream.Collectors;
import org.springframework.security.config.annotation.web.configurers.HeadersConfigurer;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.web.header.writers.CrossOriginOpenerPolicyHeaderWriter.CrossOriginOpenerPolicy;
import org.springframework.security.web.header.writers.ReferrerPolicyHeaderWriter.ReferrerPolicy;

/** Browser headers of the console, shared by the normal and the setup profile. */
final class SecurityHeaders {
    /**
     * Where the map plugin loads MapLibre GL JS from. The version is pinned by maplibre_gl_web (kMapLibreJsVersion):
     * change both together.
     */
    static final String MAPLIBRE = "https://unpkg.com/maplibre-gl@6.16.0/";
    /** CanvasKit fetches fallback fonts for characters the bundled fonts lack. */
    private static final String FALLBACK_FONTS = "https://fonts.gstatic.com";

    private SecurityHeaders() {}

    /**
     * @param mediaOrigins storage origins of the presigned photo and logo links
     * @param mapOrigins map style and tile origins of the KUNDE Maps SDK
     */
    static String contentSecurityPolicy(String mediaOrigins, String mapOrigins) {
        String media = sources(mediaOrigins);
        return String.join("; ",
                "default-src 'self'",
                "base-uri 'self'",
                "object-src 'none'",
                "frame-src 'none'",
                "frame-ancestors 'none'",
                "form-action 'self'",
                // CanvasKit compiles WebAssembly. No inline scripts and no eval of JavaScript.
                "script-src 'self' 'wasm-unsafe-eval' " + MAPLIBRE,
                // The Flutter engine adds its own style elements.
                "style-src 'self' 'unsafe-inline' " + MAPLIBRE,
                "img-src 'self' data: blob:" + media,
                "font-src 'self' data: " + FALLBACK_FONTS,
                // blob: reads a picked file; CanvasKit loads network pictures with fetch, not <img>.
                "connect-src 'self' data: blob: " + FALLBACK_FONTS + " " + MAPLIBRE + media + sources(mapOrigins),
                // The map's module worker is a blob: that imports MapLibre's worker modules.
                "worker-src 'self' blob: " + MAPLIBRE);
    }

    /** Comma-separated https origins, each with a leading space. A value that could rewrite the policy is refused. */
    private static String sources(String origins) {
        return Arrays.stream(origins.split(",")).map(String::trim).filter(o -> !o.isEmpty()).map(o -> {
            if (!o.matches("https://(\\*\\.)?[a-z0-9-]+(\\.[a-z0-9-]+)+(:[0-9]+)?")
                    || URI.create(o.replace("*.", "")).getHost() == null) {
                throw new IllegalArgumentException("Expected comma-separated HTTPS origins");
            }
            return " " + o;
        }).collect(Collectors.joining());
    }

    static void apply(HeadersConfigurer<HttpSecurity> headers, String policy) {
        headers
                // TLS ends at the hosting edge, so the request looks insecure here: send HSTS always.
                .httpStrictTransportSecurity(s -> s.requestMatcher(request -> true))
                .referrerPolicy(r -> r.policy(ReferrerPolicy.NO_REFERRER))
                .contentSecurityPolicy(c -> c.policyDirectives(policy))
                .crossOriginOpenerPolicy(c -> c.policy(CrossOriginOpenerPolicy.SAME_ORIGIN))
                .permissionsPolicyHeader(p -> p.policy("camera=(), geolocation=(), microphone=(), payment=(), usb=()"));
    }
}
