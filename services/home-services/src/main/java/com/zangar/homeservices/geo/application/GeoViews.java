package com.zangar.homeservices.geo.application;

/** What the address search, city selector and routing endpoints return. */
public final class GeoViews {
    private GeoViews() {}

    public record PlaceView(String label, String street, double latitude, double longitude) {}

    public record CityView(String city, double centerLatitude, double centerLongitude, double south, double west, double north, double east) {}

    public record CityListView(String slug, String name) {}

    public record RouteView(double distanceMeters, double durationSeconds, String profile) {}
}
