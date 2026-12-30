package com.zangar.platformcore.cities.domain;

/** A stored city with its bookkeeping. */
public record CityRecord(City city, String managedBy, boolean withdrawn, int version) {
    public static final String IMPORT = "IMPORT";
    public static final String CONTROL = "CONTROL";
}
