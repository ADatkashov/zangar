package com.zangar.homeservices.geo.domain;

/** Road routing behind one interface, so the provider can be replaced by ZANGAR Maps without touching callers. */
public interface RouteProvider {

    /** A route summary: road distance and drive time for the requested profile. */
    record Route(double distanceMeters, double durationSeconds, String profile) {}

    /** @param profile driving, walking or cycling (the provider decides how to apply it) */
    Route route(double fromLat, double fromLon, double toLat, double toLon, String profile);
}
