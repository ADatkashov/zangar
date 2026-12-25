package com.zangar.homeservices.geo.application.control;

import com.zangar.homeservices.geo.application.control.ControlGeoDtos.Coverage;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.CoverageRow;
import com.zangar.homeservices.geo.application.control.ControlGeoDtos.CoverageSummary;
import com.zangar.homeservices.geo.domain.ZoneGeometry;
import com.zangar.homeservices.geo.infrastructure.GeoCoverageRepository;
import com.zangar.homeservices.geo.infrastructure.GeoCoverageRepository.Offer;
import com.zangar.homeservices.geo.infrastructure.GeoCoverageRepository.ZoneData;
import com.zangar.homeservices.web.ControlQuery;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.UUID;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Coverage derives from configuration, never from invented numbers: a district serves the categories of the active zones that
 * include it; its services, specialists and companies are the active offers in those categories; orders are the city's orders
 * of the period whose address point lies inside one of those zones.
 */
@Service
public class ControlGeoCoverageService {
    private final GeoCoverageRepository repository;

    ControlGeoCoverageService(GeoCoverageRepository repository) {
        this.repository = repository;
    }

    @Transactional(readOnly = true)
    public Coverage coverage(String city, int days, String q, Boolean covered, int limit, int offset) {
        ControlQuery.page(limit, offset, 200);
        if (days < 1 || days > 90 || city == null || city.isBlank()) {
            throw ControlQuery.invalid("A city and 1 to 90 days are required");
        }
        String text = ControlQuery.text(q).toLowerCase();
        Set<UUID> activeCategories = repository.activeCategories();
        Map<UUID, ZoneData> zones = repository.zones(city, activeCategories);
        Map<UUID, List<UUID>> zonesOfDistrict = new HashMap<>();
        Map<UUID, Boolean> fullInclusion = new HashMap<>();
        repository.districtZones(city, zonesOfDistrict, fullInclusion);
        List<Offer> offers = repository.offers(city);
        Map<UUID, Set<UUID>> specialistsOfOffer = repository.specialistsOfOffers(city);
        List<double[]> orders = repository.orderPoints(city, days);

        List<CoverageRow> rows = new ArrayList<>();
        Set<UUID> coveredOffers = new HashSet<>();
        Set<UUID> allSpecialists = new HashSet<>();
        Set<UUID> allCompanies = new HashSet<>();
        var districts = repository.districts(city);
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
}
