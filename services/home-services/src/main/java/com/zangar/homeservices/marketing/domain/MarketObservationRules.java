package com.zangar.homeservices.marketing.domain;

import java.net.URI;
import java.net.URISyntaxException;
import java.time.LocalDate;
import java.util.Set;

/** Keeps facts apart from opinions: a confirmed fact needs its source and date and is never produced by AI. */
public final class MarketObservationRules {
    private MarketObservationRules() {}

    public static final String FACT = "confirmed_fact";
    private static final Set<String> NEVER_FACTS = Set.of("opportunity", "recommendation");

    /** Null when acceptable, otherwise the machine-readable error code. */
    public static String violation(String category, String kind, String origin, String sourceUrl, LocalDate retrievedOn,
            LocalDate today) {
        if (sourceUrl != null && !isWebAddress(sourceUrl)) return "invalid_source_url";
        if (retrievedOn != null && retrievedOn.isAfter(today)) return "invalid_retrieved_date";
        if (!FACT.equals(kind)) return null;
        if (sourceUrl == null || retrievedOn == null) return "fact_requires_source";
        return "ai".equals(origin) || NEVER_FACTS.contains(category) ? "not_a_fact" : null;
    }

    public static boolean isWebAddress(String value) {
        try {
            URI uri = new URI(value);
            return uri.getHost() != null && ("https".equals(uri.getScheme()) || "http".equals(uri.getScheme()));
        } catch (URISyntaxException e) {
            return false;
        }
    }
}
