package com.zangar.homeservices.marketing.domain;

import java.util.Optional;
import tools.jackson.databind.JsonNode;

/** A creative field is either one string for every language or an object by locale with ru as the fallback. */
public final class PushCreative {
    public static final int TITLE_MAX = 65;
    public static final int BODY_MAX = 240;

    private PushCreative() {}

    public static Optional<String> text(JsonNode creative, String field, String locale) {
        JsonNode v = creative.get(field);
        if (v == null || v.isNull()) return Optional.empty();
        String s;
        if (v.isString()) s = v.asText();
        else if (v.isObject()) s = v.hasNonNull(locale) ? v.get(locale).asText() : v.hasNonNull("ru") ? v.get("ru").asText() : null;
        else return Optional.empty();
        return s == null || s.isBlank() ? Optional.empty() : Optional.of(s.strip());
    }
}
