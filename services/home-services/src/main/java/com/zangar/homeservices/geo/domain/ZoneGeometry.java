package com.zangar.homeservices.geo.domain;

import java.util.List;

/** Plain-geometry helpers for service zones. Vertices are {latitude, longitude} in degrees. */
public final class ZoneGeometry {
    private static final double EARTH_RADIUS_KM = 6371.0088;

    private ZoneGeometry() {}

    /** Reason a polygon is unusable, or null when it is a simple polygon with a positive area. */
    public static String problem(List<double[]> p) {
        if (p.size() < 3 || p.size() > 200) {
            return "A zone needs 3 to 200 vertices";
        }
        for (double[] v : p) {
            if (!Double.isFinite(v[0]) || !Double.isFinite(v[1]) || Math.abs(v[0]) > 90 || Math.abs(v[1]) > 180) {
                return "A vertex is outside geographic bounds";
            }
        }
        if (selfIntersects(p)) {
            return "The zone outline crosses itself";
        }
        return areaKm2(p) < 0.0001 ? "The zone has no area" : null;
    }

    /** Equirectangular approximation around the centroid latitude: accurate to well under 1% for city-sized zones. */
    public static double areaKm2(List<double[]> p) {
        double lat0 = p.stream().mapToDouble(v -> v[0]).average().orElse(0);
        double kx = Math.toRadians(1) * EARTH_RADIUS_KM * Math.cos(Math.toRadians(lat0));
        double ky = Math.toRadians(1) * EARTH_RADIUS_KM;
        double sum = 0;
        for (int i = 0; i < p.size(); i++) {
            double[] a = p.get(i);
            double[] b = p.get((i + 1) % p.size());
            sum += (a[1] * kx) * (b[0] * ky) - (b[1] * kx) * (a[0] * ky);
        }
        return Math.abs(sum) / 2;
    }

    /** Ray casting. A point on the boundary may fall either way. */
    public static boolean contains(List<double[]> p, double lat, double lon) {
        boolean inside = false;
        for (int i = 0, j = p.size() - 1; i < p.size(); j = i++) {
            double[] a = p.get(i);
            double[] b = p.get(j);
            if ((a[1] > lon) != (b[1] > lon) && lat < (b[0] - a[0]) * (lon - a[1]) / (b[1] - a[1]) + a[0]) {
                inside = !inside;
            }
        }
        return inside;
    }

    private static boolean selfIntersects(List<double[]> p) {
        int n = p.size();
        for (int i = 0; i < n; i++) {
            for (int j = i + 1; j < n; j++) {
                boolean adjacent = j == i + 1 || (i == 0 && j == n - 1);
                if (!adjacent && cross(p.get(i), p.get((i + 1) % n), p.get(j), p.get((j + 1) % n))) {
                    return true;
                }
            }
        }
        return false;
    }

    private static double orient(double[] a, double[] b, double[] c) {
        return (b[1] - a[1]) * (c[0] - b[0]) - (b[0] - a[0]) * (c[1] - b[1]);
    }

    private static boolean cross(double[] a, double[] b, double[] c, double[] d) {
        double o1 = orient(a, b, c);
        double o2 = orient(a, b, d);
        double o3 = orient(c, d, a);
        double o4 = orient(c, d, b);
        return o1 * o2 < 0 && o3 * o4 < 0;
    }
}
