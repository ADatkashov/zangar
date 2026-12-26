package com.zangar.homeservices.catalog.domain;

import com.zangar.homeservices.shared.Defaults;
import com.zangar.homeservices.web.ApiException;
import java.util.Locale;
import org.springframework.http.HttpStatus;

/** The languages the catalog is translated into. A validated value is safe to use as a column suffix. */
public final class CatalogLanguage {
    private CatalogLanguage() {}


    public static String of(String raw) {
        String l = raw == null ? "ru" : raw.strip().toLowerCase(Locale.ROOT);
        if (!Defaults.LANGUAGES.contains(l)) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_language", "Language must be ru, kk or en");
        return l;
    }
}
