package com.zangar.dbrouting.routing;

import java.util.Objects;
import java.util.UUID;

/** Two-level routing key: business domain, then city. */
public record RouteKey(String domain, UUID cityId) {
    public RouteKey {
        Objects.requireNonNull(domain, "domain");
        Objects.requireNonNull(cityId, "cityId");
    }
}
