package com.zangar.homeservices.home.application;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** The customer Home screen on the wire. */
public final class HomeViews {
    private HomeViews() {}

    public record City(String slug, String name) {}

    public record Action(String type, UUID target) {}

    public record Banner(UUID id, String title, String subtitle, String cta, String imageUrl, Action action, UUID campaignId) {}

    public record Category(UUID id, String title, String icon) {}

    /** A block the screen shows, in display order. {@code title} overrides the app's own heading (a curated collection's name). */
    public record Section(String key, int limit, String title) {}

    /** {@code priceFrom} is what the customer pays; {@code originalPrice} is set while a special offer lowers it. */
    public record Card(UUID id, String title, int priceFrom, String priceType, String currency, String imageUrl, boolean favorite,
                       Integer originalPrice) {}

    public record Master(UUID id, String name, String photoUrl, String specialty, boolean verified, BigDecimal rating, long reviewCount, boolean favorite) {}

    public record Offer(UUID id, UUID serviceId, String serviceTitle, int percent, String subtitle, int priceFrom, int originalPrice,
                        String currency, String imageUrl, String endsAt) {}

    public record Repeat(UUID orderId, UUID serviceId, String title, String orderedAt, String categoryIcon) {}

    public record HomeView(City city, long unreadNotifications, List<Section> sections, List<Banner> banners, List<Category> categories,
                           List<Card> popular, List<Master> masters, List<Card> seasonal, List<Offer> specialOffers,
                           List<Card> recommended, List<Card> recentlyViewed, List<Repeat> repeatOrders, List<Card> newServices) {}

    public record SectionPage(String section, String title, List<Card> items, int page, boolean hasMore) {}

    public record MasterProfile(Master master, Integer experienceYears, String partnerName, List<Card> services) {}
}
