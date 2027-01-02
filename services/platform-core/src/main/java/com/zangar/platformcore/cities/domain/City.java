package com.zangar.platformcore.cities.domain;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;
import java.util.regex.Pattern;

/** A directory entry. The id is derived from the slug and never changes. */
public record City(UUID id, String slug, Details details) {
    private static final Pattern SLUG = Pattern.compile("[a-z][a-z-]{1,39}");

    /** The city key every domain and the shard registry derive: UUID v3 of {@code zangar:city:<slug>}. */
    public static UUID idOf(String slug) {
        return UUID.nameUUIDFromBytes(("zangar:city:" + slug).getBytes(java.nio.charset.StandardCharsets.UTF_8));
    }

    public record Point(BigDecimal lat, BigDecimal lon) { }

    public record Bounds(BigDecimal south, BigDecimal west, BigDecimal north, BigDecimal east) { }

    /** What may be changed. Coordinates are kept with six decimals. */
    public record Details(UUID regionId, String nameRu, String nameKk, String nameEn, String timeZone, Point center,
            Bounds bounds, boolean active) {

        public Details {
            center = center == null ? null : new Point(scale(center.lat()), scale(center.lon()));
            bounds = bounds == null ? null : new Bounds(scale(bounds.south()), scale(bounds.west()),
                    scale(bounds.north()), scale(bounds.east()));
        }

        private static BigDecimal scale(BigDecimal value) {
            return value == null ? null : value.setScale(6, RoundingMode.HALF_UP);
        }

        /** The name of the first invalid field, or null. */
        public String invalidField() {
            if (!named(nameRu) || !named(nameKk) || !named(nameEn)) {
                return "name";
            }
            if (timeZone == null || !ZoneId.getAvailableZoneIds().contains(timeZone)) {
                return "timeZone";
            }
            if (center != null && !(within(center.lat(), 90) && within(center.lon(), 180))) {
                return "center";
            }
            return bounds != null && !validBounds() ? "bounds" : null;
        }

        private boolean validBounds() {
            return within(bounds.south(), 90) && within(bounds.north(), 90) && within(bounds.west(), 180)
                    && within(bounds.east(), 180) && bounds.south().compareTo(bounds.north()) < 0
                    && bounds.west().compareTo(bounds.east()) < 0;
        }

        private static boolean named(String name) {
            return name != null && !name.isBlank() && name.length() <= 80;
        }

        private static boolean within(BigDecimal value, int limit) {
            return value != null && value.abs().compareTo(BigDecimal.valueOf(limit)) <= 0;
        }
    }

    public static boolean validSlug(String slug) {
        return slug != null && SLUG.matcher(slug).matches();
    }

    /** The row of the import checksum; a region is assigned by Control and is not part of a domain export. */
    public List<String> checksumRow() {
        Point c = details.center();
        Bounds b = details.bounds();
        return List.of(slug, details.nameRu(), details.nameKk(), details.nameEn(), Boolean.toString(details.active()),
                details.timeZone(), text(c == null ? null : c.lat()), text(c == null ? null : c.lon()),
                text(b == null ? null : b.south()), text(b == null ? null : b.west()),
                text(b == null ? null : b.north()), text(b == null ? null : b.east()));
    }

    private static String text(BigDecimal value) {
        return value == null ? "" : value.toPlainString();
    }
}
