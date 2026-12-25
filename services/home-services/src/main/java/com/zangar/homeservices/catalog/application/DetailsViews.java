package com.zangar.homeservices.catalog.application;

import java.math.BigDecimal;
import java.util.List;
import java.util.UUID;

/** The client "service details" screen. */
public final class DetailsViews {
    private DetailsViews() {}

    public record City(String slug, String name) {}
    public record CategoryRef(UUID id, String title) {}
    public record GalleryImage(UUID id, String url, String revision, int order, boolean primary, boolean available) {}
    /** amount is whole tenge (no floating point); null when the price is not a number (negotiable, after diagnostics). */
    public record Price(String type, Integer amount, String currency) {}
    public record Benefit(String type, Integer months) {}
    public record Work(UUID id, String title, int order) {}
    public record Master(UUID id, String name, String photoUrl, String specialty, Integer experienceYears, BigDecimal rating,
                  long reviewCount, boolean verified, boolean available) {}
    public record Order(boolean available, String reason) {}
    public record Details(UUID id, String title, String description, CategoryRef category, City city, List<GalleryImage> gallery,
                   BigDecimal rating, long reviewCount, Price price, List<Benefit> benefits, List<Work> included,
                   Master specialist, boolean favorite, Order order) {}
}
