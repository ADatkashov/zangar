package com.zangar.beauty.salon.domain;

import java.time.LocalTime;
import java.util.List;
import java.util.UUID;

/** Everything a guest may see about one salon. */
public record SalonDetail(
        SalonCard salon,
        String timezone,
        List<Hours> workingHours,
        List<String> gallery,
        List<Offer> services,
        List<Master> specialists) {

    public record Hours(int weekday, LocalTime startTime, LocalTime endTime) {}

    public record Offer(
            UUID id, UUID categoryId, String categoryCode, String title, String description, String priceType,
            int priceFromTenge, String currency, int durationMinutes, int bufferMinutes, String imageUrl) {}

    public record Master(UUID id, String name, String photoUrl) {}
}
