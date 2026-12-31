package com.zangar.homeservices.marketing.api.client;

import com.zangar.homeservices.marketing.application.DeepLinkModels.Resolved;
import com.zangar.homeservices.marketing.application.DeepLinkService;
import com.zangar.homeservices.web.ApiException;
import jakarta.servlet.http.HttpServletRequest;
import java.net.URI;
import java.util.Collections;
import java.util.Locale;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

/**
 * Public: {@code /l/{code}} is what a person without the app (or without a verified app link) sees. It opens nothing by itself and
 * counts nothing; the app reports the open once it has followed the link.
 */
@RestController
class DeepLinkPageController {
    private static final MediaType HTML = MediaType.parseMediaType("text/html;charset=UTF-8");

    private final DeepLinkService links;
    private final String androidStore;
    private final String iosStore;

    DeepLinkPageController(DeepLinkService links, @Value("${zangar.marketing-links.android-store-url:}") String androidStore,
                           @Value("${zangar.marketing-links.ios-store-url:}") String iosStore) {
        this.links = links;
        this.androidStore = httpsOrNull(androidStore);
        this.iosStore = httpsOrNull(iosStore);
    }

    @GetMapping("/l/{code}")
    ResponseEntity<String> page(@PathVariable String code, @RequestParam(required = false) String lang, HttpServletRequest request) {
        String appLink = null;
        try {
            appLink = appLink(links.resolve(code));
        } catch (ApiException e) {
            if (e.status() != HttpStatus.NOT_FOUND) throw e;
        }
        return ResponseEntity.status(appLink == null ? HttpStatus.NOT_FOUND : HttpStatus.OK)
                .contentType(HTML)
                .header("Content-Security-Policy", DeepLinkPage.CONTENT_SECURITY_POLICY)
                .header("Referrer-Policy", "no-referrer")
                .header("Vary", "Accept-Language")
                .body(DeepLinkPage.render(language(lang, request), appLink, androidStore, iosStore));
    }

    /** The custom scheme of the app that handles the target; the code is the one from the registry. */
    private static String appLink(Resolved link) {
        String scheme = "partner_signup".equals(link.target()) ? "zangar-business" : "zangar";
        return scheme + "://l/" + link.code();
    }

    private static String language(String requested, HttpServletRequest request) {
        if (DeepLinkPage.supports(requested)) return requested;
        if (request.getHeader("Accept-Language") != null) {
            for (Locale locale : Collections.list(request.getLocales())) {
                if (DeepLinkPage.supports(locale.getLanguage())) return locale.getLanguage();
            }
        }
        return "ru";
    }

    private static String httpsOrNull(String address) {
        try {
            URI uri = URI.create(address.strip());
            return "https".equals(uri.getScheme()) && uri.getHost() != null && uri.getUserInfo() == null ? uri.toString() : null;
        } catch (IllegalArgumentException e) {
            return null;
        }
    }
}
