package com.zangar.homeservices.geo.application;

import com.zangar.homeservices.geo.application.ControlGeoDtos.Coverage;
import com.zangar.homeservices.geo.application.ControlGeoDtos.CoverageRow;
import com.zangar.homeservices.geo.application.ControlGeoDtos.CoverageSummary;
import com.zangar.homeservices.geo.domain.ZoneGeometry;
import com.zangar.homeservices.web.ControlQuery;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Coverage derives from configuration, never from invented numbers: a district serves the categories of the active zones that
 * include it; its services, specialists and companies are the active offers in those categories; orders are the city's orders
 * of the period whose address point lies inside one of those zones.
 */
@Service
public class ControlGeoCoverageService {
    private record ZoneData(UUID id, boolean all, Set<UUID> categories, List<double[]> polygon) {}

    private record Offer(UUID id, UUID partner, UUID category) {}

    private final JdbcClient jdbc;

    public ControlGeoCoverageService(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    @Transactional(readOnly = true)
    public Coverage coverage(String city, int days, String q, Boolean covered, int limit, int offset) {
        ControlQuery.page(limit, offset, 200);
        if (days < 1 || days > 90 || city == null || city.isBlank()) {
            throw ControlQuery.invalid("A city and 1 to 90 days are required");
        }
        String text = ControlQuery.text(q).toLowerCase();
        Set<UUID> activeCategories = new HashSet<>(jdbc.sql("SELECT id FROM service_category WHERE active").query(UUID.class).list());
        Map<UUID, ZoneData> zones = zones(city, activeCategories);
        Map<UUID, List<UUID>> zonesOfDistrict = new HashMap<>();
        Map<UUID, Boolean> fullInclusion = new HashMap<>();
        jdbc.sql("SELECT l.district_id, l.zone_id, l.partial FROM geo_zone_district l JOIN geo_zone z ON z.id = l.zone_id WHERE z.active AND z.city_slug = :c")
                .param("c", city).query((rs, n) -> {
                    UUID d = rs.getObject(1, UUID.class);
                    zonesOfDistrict.computeIfAbsent(d, k -> new ArrayList<>()).add(rs.getObject(2, UUID.class));
                    fullInclusion.merge(d, !rs.getBoolean(3), Boolean::logicalOr);
                    return 0;
                }).list();
        List<Offer> offers = jdbc.sql("SELECT id, partner_id, category_id FROM service_offer WHERE active AND city = :c LIMIT 5000").param("c", city)
                .query((rs, n) -> new Offer(rs.getObject(1, UUID.class), rs.getObject(2, UUID.class), rs.getObject(3, UUID.class))).list();
        Map<UUID, Set<UUID>> specialistsOfOffer = new HashMap<>();
        jdbc.sql("SELECT os.offer_id, os.specialist_id FROM offer_specialist os JOIN specialist s ON s.id = os.specialist_id JOIN service_offer o ON o.id = os.offer_id "
                        + "WHERE os.active AND s.active AND o.active AND o.city = :c").param("c", city)
                .query((rs, n) -> specialistsOfOffer.computeIfAbsent(rs.getObject(1, UUID.class), k -> new HashSet<>()).add(rs.getObject(2, UUID.class))).list();
        List<double[]> orders = jdbc.sql("SELECT b.latitude, b.longitude FROM booking_request b JOIN service_offer o ON o.id = b.offer_id "
                        + "WHERE o.city = :c AND b.created_at >= :since AND b.latitude IS NOT NULL LIMIT 50000")
                .param("c", city).param("since", OffsetDateTime.now().minusDays(days))
                .query((rs, n) -> new double[]{rs.getDouble(1), rs.getDouble(2)}).list();

        List<CoverageRow> rows = new ArrayList<>();
        Set<UUID> coveredOffers = new HashSet<>();
        Set<UUID> allSpecialists = new HashSet<>();
        Set<UUID> allCompanies = new HashSet<>();
        var districts = jdbc.sql("SELECT id, name_ru, name_kk, name_en, active FROM geo_district WHERE city_slug = :c AND active ORDER BY lower(name_ru), id")
                .param("c", city).query((rs, n) -> new Object[]{rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getString(4), rs.getBoolean(5)}).list();
        for (Object[] d : districts) {
            List<ZoneData> mine = zonesOfDistrict.getOrDefault((UUID) d[0], List.of()).stream().map(zones::get).filter(z -> z != null).toList();
            boolean all = mine.stream().anyMatch(ZoneData::all);
            Set<UUID> available = new HashSet<>();
            mine.forEach(z -> available.addAll(z.categories()));
            if (all) {
                available.addAll(activeCategories);
            }
            Set<UUID> specialists = new HashSet<>();
            Set<UUID> companies = new HashSet<>();
            long services = 0;
            for (Offer o : offers) {
                if (o.category() == null ? all : available.contains(o.category())) {
                    services++;
                    companies.add(o.partner());
                    specialists.addAll(specialistsOfOffer.getOrDefault(o.id(), Set.of()));
                    coveredOffers.add(o.id());
                }
            }
            allSpecialists.addAll(specialists);
            allCompanies.addAll(companies);
            double pct = activeCategories.isEmpty() ? 0 : Math.round(1000.0 * available.stream().filter(activeCategories::contains).count() / activeCategories.size()) / 10.0;
            long orderCount = orders.stream().filter(p -> mine.stream().anyMatch(z -> ZoneGeometry.contains(z.polygon(), p[0], p[1]))).count();
            if ((text.isEmpty() || ((String) d[1]).toLowerCase().contains(text)) && (covered == null || covered == pct > 0)) {
                rows.add(new CoverageRow((UUID) d[0], (String) d[1], (String) d[2], (String) d[3], (Boolean) d[4], pct,
                        !mine.isEmpty() && !fullInclusion.getOrDefault((UUID) d[0], false), services, specialists.size(), companies.size(), orderCount));
            }
        }
        double average = districts.isEmpty() ? 0 : Math.round(10.0 * rows.stream().mapToDouble(CoverageRow::coveragePercent).sum() / Math.max(1, rows.size())) / 10.0;
        var summary = new CoverageSummary(districts.size(), coveredOffers.size(), rows.isEmpty() ? 0 : average, allSpecialists.size(), allCompanies.size());
        return new Coverage(city, days, summary, rows.size(), rows.stream().skip(offset).limit(limit).toList());
    }

    private Map<UUID, ZoneData> zones(String city, Set<UUID> activeCategories) {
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
