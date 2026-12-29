package com.zangar.dbrouting.registry;

import java.nio.charset.StandardCharsets;
import java.util.UUID;

/**
 * The city part of a route key, derived from the slug alone, so domains agree without calling each other. Same value
 * as {@code city_id_of(slug)} in the registry and in the domain databases.
 */
public final class CityIds {
    private CityIds() { }

    public static UUID of(String slug) {
        return UUID.nameUUIDFromBytes(("zangar:city:" + slug).getBytes(StandardCharsets.UTF_8));
    }
}
