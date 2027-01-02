package com.zangar.homeservices.catalog.domain;

import java.util.Locale;
import java.util.Optional;

/** The orders a customer can browse services in. */
public enum ServiceSort {
    POPULAR, PRICE_ASC, PRICE_DESC, RATING;

    public static Optional<ServiceSort> of(String value) {
        for (ServiceSort sort : values()) {
            if (sort.name().toLowerCase(Locale.ROOT).equals(value)) {
                return Optional.of(sort);
            }
        }
        return Optional.empty();
    }
}
