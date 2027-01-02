package com.zangar.beauty.shared;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

/**
 * The parts of the global data channel (ADR-025) that are switched on here. All are off by default, and each needs
 * {@code zangar.global.enabled}: the central audit can be on without any personal data being copied.
 */
@Component
public class GlobalSwitches {
    private final boolean identity;
    private final boolean companies;
    private final boolean cities;

    GlobalSwitches(@Value("${zangar.global.enabled:false}") boolean channel,
                   @Value("${zangar.global.identity.enabled:false}") boolean identity,
                   @Value("${zangar.global.companies.enabled:false}") boolean companies,
                   @Value("${zangar.global.cities.enabled:false}") boolean cities) {
        if (!channel && (identity || companies || cities)) {
            throw new IllegalStateException("zangar.global.identity, companies and cities need zangar.global.enabled");
        }
        this.identity = identity;
        this.companies = companies;
        this.cities = cities;
    }

    /** Operators, devices, push preferences and account deletion. */
    public boolean identity() {
        return identity;
    }

    /** Salon profiles with their members. */
    public boolean companies() {
        return companies;
    }

    /** A new salon needs a city of the platform's registry. */
    public boolean cities() {
        return cities;
    }
}
