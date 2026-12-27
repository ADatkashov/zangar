package com.zangar.beauty.catalog.domain;

import com.zangar.beauty.web.ApiException;
import java.util.Set;
import org.springframework.http.HttpStatus;

/** Supported content languages and the Russian fallback for untranslated catalog text. */
public final class Languages {
    /** Language of staff views and of requests that do not ask for one. */
    public static final String DEFAULT = "ru";
    private static final Set<String> LANGS = Set.of(DEFAULT, "kk", "en");

    private Languages() {}

    public static String language(String lang) {
        String value = lang == null ? DEFAULT : lang;
        if (!LANGS.contains(value)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_language", "Language must be ru, kk or en");
        }
        return value;
    }

    public static String localized(String language, String ru, String kk, String en) {
        if ("en".equals(language) && en != null && !en.isBlank()) return en;
        if ("kk".equals(language) && kk != null && !kk.isBlank()) return kk;
        return ru;
    }
}
