package com.zangar.homeservices.marketing.api.client;

import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Pattern;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * The files by which Android and iOS verify that the client app may open {@code /l/*} of this host. Built from configuration only:
 * without well formed values a file does not exist (404), so nothing made up is ever published.
 */
@RestController
class AppAssociationController {
    private static final Pattern PACKAGE = Pattern.compile("[a-z][a-z0-9_]*(\\.[a-z][a-z0-9_]*)+");
    private static final Pattern FINGERPRINT = Pattern.compile("([0-9A-F]{2}:){31}[0-9A-F]{2}");
    private static final Pattern APP_ID = Pattern.compile("[A-Z0-9]{10}(\\.[A-Za-z0-9-]+){2,}");

    private final List<Object> android;
    private final Map<String, Object> apple;

    AppAssociationController(@Value("${zangar.marketing-links.android-package:}") String androidPackage,
                             @Value("${zangar.marketing-links.android-sha256:}") String fingerprints,
                             @Value("${zangar.marketing-links.ios-app-id:}") String iosAppId) {
        this.android = android(androidPackage.strip(), fingerprints.strip());
        this.apple = apple(iosAppId.strip());
    }

    @GetMapping("/.well-known/assetlinks.json")
    ResponseEntity<Object> assetLinks() {
        return serve(android);
    }

    @GetMapping("/.well-known/apple-app-site-association")
    ResponseEntity<Object> appleAssociation() {
        return serve(apple);
    }

    private static ResponseEntity<Object> serve(Object file) {
        return file == null ? ResponseEntity.notFound().build()
                : ResponseEntity.ok().contentType(MediaType.APPLICATION_JSON).body(file);
    }

    private static List<Object> android(String appPackage, String fingerprints) {
        if (appPackage.isEmpty() && fingerprints.isEmpty()) return null;
        List<String> prints = Arrays.stream(fingerprints.split(",")).map(f -> f.strip().toUpperCase(Locale.ROOT)).toList();
        if (!PACKAGE.matcher(appPackage).matches() || !prints.stream().allMatch(f -> FINGERPRINT.matcher(f).matches())) {
            return ignored("assetlinks.json");
        }
        return List.of(Map.of("relation", List.of("delegate_permission/common.handle_all_urls"), "target",
                Map.of("namespace", "android_app", "package_name", appPackage, "sha256_cert_fingerprints", prints)));
    }

    private static Map<String, Object> apple(String appId) {
        if (appId.isEmpty()) return null;
        if (!APP_ID.matcher(appId).matches()) return ignored("apple-app-site-association");
        return Map.of("applinks",
                Map.of("details", List.of(Map.of("appIDs", List.of(appId), "components", List.of(Map.of("/", "/l/*"))))));
    }

    private static <T> T ignored(String file) {
        LoggerFactory.getLogger(AppAssociationController.class).warn("{} is not served: its settings are incomplete or malformed", file);
        return null;
    }
}
