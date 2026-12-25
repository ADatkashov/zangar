package com.zangar.homeservices.booking.domain;

/** The bounding box of a city: south, west, north, east. */
public record CityBox(double south, double west, double north, double east) {
    public boolean contains(double lat, double lon) { return lat >= south && lat <= north && lon >= west && lon <= east; }
}
