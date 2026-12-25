package com.zangar.homeservices.geo.domain;

import java.util.List;

/** Address search and reverse lookup behind one interface, so the provider can be replaced by ZANGAR Maps without touching callers. */
public interface GeoProvider {
    /** A place: a display label, the street line for the order and the point. */
    record Place(String label, String street, double latitude, double longitude) {}

    /** The search area; coordinates only, the provider decides how to apply it. */
    record Area(double south, double west, double north, double east) {}

    /** @param lang ru, kk or en */
    List<Place> search(String query, Area area, String lang);

    /** The nearest address of the point, or null when nothing is known there. */
    Place reverse(double latitude, double longitude, String lang);
}
