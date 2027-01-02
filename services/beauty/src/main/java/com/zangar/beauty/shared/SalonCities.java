package com.zangar.beauty.shared;

import java.util.Optional;

/** The global city registry as this service sees it. There is an implementation only while the channel is on. */
public interface SalonCities {
    /**
     * Time zone of an active city; empty while the registry has not been received. A city the received registry does
     * not know, or has switched off, is refused.
     */
    Optional<String> timeZoneOf(String slug);
}
