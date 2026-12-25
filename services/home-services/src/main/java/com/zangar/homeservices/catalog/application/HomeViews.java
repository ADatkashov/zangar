package com.zangar.homeservices.catalog.application;

import java.util.List;
import java.util.UUID;

/** The client Home screen. */
public final class HomeViews {
    private HomeViews() {}

    public record City(String slug, String name) {}

    public record Action(String type, UUID target) {}

    public record Banner(UUID id, String title, String subtitle, String cta, String imageUrl, Action action, UUID campaignId) {}

    public record Category(UUID id, String title, String icon) {}

    public record Popular(UUID id, String title, int priceFrom, String priceType, String currency, String imageUrl, boolean favorite) {}

    public record HomeView(City city, long unreadNotifications, List<Banner> banners, List<Category> categories, List<Popular> popular) {}
}
