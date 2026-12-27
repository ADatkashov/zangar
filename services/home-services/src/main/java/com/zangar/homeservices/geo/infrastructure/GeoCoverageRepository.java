package com.zangar.homeservices.geo.infrastructure;

import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The configuration and order points the district coverage is derived from. */
@Repository
public class GeoCoverageRepository {
    public record ZoneData(UUID id, boolean all, Set<UUID> categories, List<double[]> polygon) {}

    public record Offer(UUID id, UUID partner, UUID category) {}

    private final JdbcClient jdbc;

    GeoCoverageRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Set<UUID> activeCategories() {
        return new HashSet<>(jdbc.sql("SELECT id FROM service_category WHERE active").query(UUID.class).list());
    }

    /** Fills the active zones of each district and whether any of them includes the district fully. */
    public void districtZones(String city, Map<UUID, List<UUID>> zonesOfDistrict, Map<UUID, Boolean> fullInclusion) {
        jdbc.sql("SELECT l.district_id, l.zone_id, l.partial FROM geo_zone_district l JOIN geo_zone z ON z.id = l.zone_id WHERE z.active AND z.city_slug = :c")
                .param("c", city).query((rs, n) -> {
                    UUID d = rs.getObject(1, UUID.class);
                    zonesOfDistrict.computeIfAbsent(d, k -> new ArrayList<>()).add(rs.getObject(2, UUID.class));
                    fullInclusion.merge(d, !rs.getBoolean(3), Boolean::logicalOr);
                    return 0;
                }).list();
    }

    public List<Offer> offers(String city) {
        return jdbc.sql("SELECT id, partner_id, category_id FROM service_offer WHERE active AND city = :c LIMIT 5000").param("c", city)
                .query((rs, n) -> new Offer(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getObject(3, UUID.class))).list();
    }

    public Map<UUID, Set<UUID>> specialistsOfOffers(String city) {
        Map<UUID, Set<UUID>> specialistsOfOffer = new HashMap<>();
        jdbc.sql("SELECT os.offer_id, os.specialist_id FROM offer_specialist os JOIN specialist s ON s.id = os.specialist_id JOIN service_offer o ON o.id = os.offer_id "
                        + "WHERE os.active AND s.active AND o.active AND o.city = :c").param("c", city)
                .query((rs, n) -> specialistsOfOffer.computeIfAbsent(rs.getObject(1, UUID.class), k -> new HashSet<>()).add(rs.getObject(2, UUID.class))).list();
        return specialistsOfOffer;
    }

    public List<double[]> orderPoints(String city, int days) {
        return jdbc.sql("SELECT b.latitude, b.longitude FROM booking_request b JOIN service_offer o ON o.id = b.offer_id "
                        + "WHERE o.city = :c AND b.created_at >= :since AND b.latitude IS NOT NULL LIMIT 50000")
                .param("c", city).param("since", OffsetDateTime.now().minusDays(days))
                .query((rs, n) -> new double[]{rs.getDouble(1), rs.getDouble(2)}).list();
    }

    /** id, name_ru, name_kk, name_en, active. */
    public List<Object[]> districts(String city) {
        return jdbc.sql("SELECT id, name_ru, name_kk, name_en, active FROM geo_district WHERE city_slug = :c AND active ORDER BY lower(name_ru), id")
                .param("c", city).query((rs, n) -> new Object[]{rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getBoolean(5)}).list();
    }

    public Map<UUID, ZoneData> zones(String city, Set<UUID> activeCategories) {
        Map<UUID, ZoneData> out = new HashMap<>();
        jdbc.sql("SELECT id, all_categories, CAST(polygon AS text) FROM geo_zone WHERE active AND city_slug = :c").param("c", city).query((rs, n) -> {
            UUID id = rs.getObject(1, UUID.class);
            Set<UUID> cats = new HashSet<>(jdbc.sql("SELECT category_id FROM geo_zone_category WHERE zone_id = :z").param("z", id).query(UUID.class).list());
            List<double[]> poly = new ArrayList<>();
            var m = java.util.regex.Pattern.compile("-?\\d+(?:\\.\\d+)?(?:[eE][+-]?\\d+)?").matcher(rs.getString(3));
            while (m.find()) {
                double lat = Double.parseDouble(m.group());
                if (m.find()) {
                    poly.add(new double[]{lat, Double.parseDouble(m.group())});
                }
            }
            out.put(id, new ZoneData(id, rs.getBoolean(2), cats, poly));
            return 0;
        }).list();
        return out;
    }
}
