package com.zangar.homeservices.geo.domain;

import com.zangar.homeservices.web.ApiException;
import org.springframework.http.HttpStatus;

/** A city's centre and bounding box: within geographic bounds, all four sides or none, centre inside. */
public final class GeoBox {
    private GeoBox() {}

    private static boolean outside(Double value, double bound) {
        return value != null && (!Double.isFinite(value) || Math.abs(value) > bound);
    }

    public static void validate(Double centerLat, Double centerLon, Double south, Double west, Double north, Double east) {
        if (outside(centerLat, 90) || outside(south, 90) || outside(north, 90)
                || outside(centerLon, 180) || outside(west, 180) || outside(east, 180)) {
            throw invalidBox("Latitude or longitude outside geographic bounds");
        }
        boolean anyBox = south != null || west != null || north != null || east != null;
        boolean allBox = south != null && west != null && north != null && east != null;
        if (anyBox && !allBox) {
            throw invalidBox("A city geo box needs all four bounds or none");
        }
        if (allBox && (south >= north || west >= east)) {
            throw invalidBox("Geo box south/west must be below north/east");
        }
        if ((centerLat == null) != (centerLon == null)) {
            throw invalidBox("Center coordinates come as a pair");
        }
        if (allBox && centerLat != null
                && (centerLat < south || centerLat > north || centerLon < west || centerLon > east)) {
            throw invalidBox("City center must lie inside its geo box");
        }
    }

    private static ApiException invalidBox(String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_geo_box", message);
    }
}
