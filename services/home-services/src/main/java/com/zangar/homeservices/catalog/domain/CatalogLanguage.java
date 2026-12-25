package com.zangar.homeservices.catalog.domain;

import com.zangar.homeservices.web.ApiException;
import java.util.Locale;
import java.util.Set;
import org.springframework.http.HttpStatus;

/** The languages the catalog is translated into. A validated value is safe to use as a column suffix. */
public final class CatalogLanguage {
    private CatalogLanguage() {}

    private static final Set<String> LANGS = Set.of("ru", "kk", "en");

    public static String of(String raw) {
        String l = raw == null ? "ru" : raw.strip().toLowerCase(Locale.ROOT);
        if (!LANGS.contains(l)) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_language", "Language must be ru, kk or en");
        return l;
    }
}
