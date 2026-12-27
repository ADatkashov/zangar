package com.zangar.homeservices.geo.domain;

import java.util.List;
import org.junit.jupiter.api.Test;
import static org.assertj.core.api.Assertions.assertThat;

class ZoneGeometryTest {
    private static final List<double[]> SQUARE = List.of(new double[]{43.20, 76.80}, new double[]{43.20, 76.90},
            new double[]{43.30, 76.90}, new double[]{43.30, 76.80});

    @Test void simplePolygonHasAreaAndNoProblem() {
        assertThat(ZoneGeometry.problem(SQUARE)).isNull();
        // about 0.1 deg lat (11.1 km) by 0.1 deg lon (8.1 km at 43.25N)
        assertThat(ZoneGeometry.areaKm2(SQUARE)).isBetween(85.0, 95.0);
    }

    @Test void bowTieIsRejected() {
        var bow = List.of(new double[]{43.20, 76.80}, new double[]{43.30, 76.90}, new double[]{43.30, 76.80}, new double[]{43.20, 76.90});
        assertThat(ZoneGeometry.problem(bow)).contains("crosses itself");
    }

    @Test void tooFewVerticesAndOutOfRangeAreRejected() {
        assertThat(ZoneGeometry.problem(SQUARE.subList(0, 2))).contains("3 to 200");
        var bad = List.of(new double[]{95, 10}, new double[]{10, 10}, new double[]{10, 20});
        assertThat(ZoneGeometry.problem(bad)).contains("bounds");
        var line = List.of(new double[]{43.2, 76.8}, new double[]{43.2, 76.9}, new double[]{43.2, 77.0});
        assertThat(ZoneGeometry.problem(line)).contains("no area");
    }

    @Test void containsDistinguishesInsideFromOutside() {
        assertThat(ZoneGeometry.contains(SQUARE, 43.25, 76.85)).isTrue();
        assertThat(ZoneGeometry.contains(SQUARE, 43.35, 76.85)).isFalse();
        assertThat(ZoneGeometry.contains(SQUARE, 43.25, 76.95)).isFalse();
    }
}
