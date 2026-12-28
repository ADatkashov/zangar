package com.zangar.beauty.salon.domain;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** Public summary of a salon. Unknown values are null, never invented. */
public record SalonCard(
        UUID id,
        String name,
        String city,
        String addressText,
        BigDecimal latitude,
        BigDecimal longitude,
        String logoUrl,
        String photoUrl,
        BigDecimal ratingAverage,
        int ratingCount,
        Integer minPriceTenge,
        List<String> categoryCodes,
        Integer distanceMeters) {
    public SalonCard at(Integer distance) {
        return new SalonCard(id, name, city, addressText, latitude, longitude, logoUrl, photoUrl, ratingAverage, ratingCount,
                minPriceTenge, categoryCodes, distance);
    }
}
