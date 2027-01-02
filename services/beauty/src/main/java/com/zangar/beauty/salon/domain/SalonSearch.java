package com.zangar.beauty.salon.domain;

import com.zangar.beauty.web.ApiException;
import java.math.BigDecimal;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;

/** A checked public salon search. */
public record SalonSearch(
        String city, UUID categoryId, String query, String sort, BigDecimal latitude, BigDecimal longitude,
        boolean availableToday, int page, int size) {
    private static final Set<String> SORTS = Set.of("rating", "name", "distance");
    private static final int MAX_QUERY = 120;
    private static final int MAX_SIZE = 50;

    public SalonSearch {
        boolean oneCoordinate = (latitude == null) != (longitude == null);
        if (query.length() > MAX_QUERY || page < 0 || size < 1 || size > MAX_SIZE || !SORTS.contains(sort) || oneCoordinate
                || ("distance".equals(sort) && latitude == null)
                || (latitude != null && (latitude.abs().intValue() > 90 || longitude.abs().intValue() > 180))) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid salon search parameters");
        }
    }
}
