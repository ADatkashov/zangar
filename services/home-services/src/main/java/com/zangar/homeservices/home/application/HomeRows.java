package com.zangar.homeservices.home.application;

import com.zangar.homeservices.home.application.HomeViews.*;
import java.math.BigDecimal;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Map;
import java.util.UUID;

/** What the database returns for Home: image object keys, not URLs, so a cached row never carries an expired link. */
public final class HomeRows {
    private HomeRows() {}

    public record BannerRow(UUID id, String title, String subtitle, String cta, String imageKey, Action action, UUID campaignId) {}

    public record CardRow(UUID id, String title, int price, int basePrice, String priceType, String currency, String imageKey) {}

    public record MasterRow(UUID id, String name, String photoKey, String specialty, boolean verified, BigDecimal rating, long reviews,
                            Integer experienceYears, String partnerName, UUID partnerId) {}

    public record OfferRow(UUID id, UUID serviceId, String serviceTitle, int percent, String subtitle, int price, int basePrice,
                           String currency, String imageKey, OffsetDateTime endsAt) {}

    public record RepeatRow(UUID orderId, UUID serviceId, String title, OffsetDateTime orderedAt, String categoryIcon) {}

    public record Layout(List<Section> sections, Map<String, Integer> limits) {}

    /** The part of Home that is the same for everyone in one city and language. */
    public record Shared(City city, List<Section> sections, List<BannerRow> banners, List<Category> categories, List<CardRow> popular,
                         List<MasterRow> masters, List<CardRow> seasonal, List<OfferRow> offers, List<CardRow> recommended,
                         List<CardRow> newServices) {}
}
