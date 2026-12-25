package com.zangar.homeservices.catalog.application;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** The catalog search tabs: categories, services, masters and companies. */
public final class BrowseViews {
    private BrowseViews() {}

    public record Filter(UUID id, String title) {}

    public record Category(UUID id, String slug, String title, String description, String icon, String imageUrl,
                    BigDecimal rating, long reviewCount, int sortOrder, boolean available) {}

    public record CategoryPage(String city, List<Filter> filters, List<Category> items, boolean hasMore) {}

    public record ServiceItem(UUID id, String title, String description, UUID categoryId, int priceFrom, String priceType, String currency,
                       String imageUrl, BigDecimal rating, long reviewCount, boolean favorite) {}

    public record ServicePage(String city, long total, List<ServiceItem> items, boolean hasMore) {}

    public record MasterItem(UUID id, String name, String photoUrl, String specialty, boolean verified, BigDecimal rating,
                      long reviewCount, Integer experienceYears, String partnerName) {}

    public record MasterPage(String city, long total, List<MasterItem> items, boolean hasMore) {}

    public record CompanyItem(UUID id, String name, String city, long serviceCount, BigDecimal rating, long reviewCount, String imageUrl) {}

    public record CompanyPage(String city, long total, List<CompanyItem> items, boolean hasMore) {}
}
