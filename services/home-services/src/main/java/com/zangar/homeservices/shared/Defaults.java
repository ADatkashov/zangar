package com.zangar.homeservices.shared;

import java.util.List;

/** Product defaults used by more than one module. */
public final class Defaults {
    /** Slug of the city assumed when the user has not chosen one; it is listed first in city selectors. */
    public static final String CITY = "almaty";

    /** Content languages, the default one first. */
    public static final List<String> LANGUAGES = List.of("ru", "kk", "en");

    private Defaults() {}
}
