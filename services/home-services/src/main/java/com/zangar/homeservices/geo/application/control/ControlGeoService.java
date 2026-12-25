package com.zangar.homeservices.geo.application.control;

import com.zangar.homeservices.geo.application.control.ControlGeoDtos.*;
import com.zangar.homeservices.geo.domain.ZoneGeometry;
import com.zangar.homeservices.geo.infrastructure.GeoDistrictRepository;
import com.zangar.homeservices.geo.infrastructure.GeoZoneRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.web.ControlQuery;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.HashSet;
import java.util.List;
import java.util.Set;
import java.util.UUID;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Districts and service zones. A zone is a validated polygon of one city with the districts and categories it serves. */
@Service
public class ControlGeoService {
    private final GeoDistrictRepository districtRows;
    private final GeoZoneRepository zoneRows;

    ControlGeoService(GeoDistrictRepository districtRows, GeoZoneRepository zoneRows) {
        this.districtRows = districtRows;
        this.zoneRows = zoneRows;
    }

    private static ApiException unprocessable(String code, String message) {
        return new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, code, message);
    }

    private void requireCity(String city) {
        if (!districtRows.cityExists(city)) {
            throw unprocessable("invalid_city", "Unknown city");
        }
    }

    // ---- districts ----------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<District> districts(String city) {
        return districtRows.list(city);
    }

    @Transactional
    public District createDistrict(Jwt actor, DistrictInput in) {
        requireCity(in.city());
        UUID id = UUID.randomUUID();
        try {
            districtRows.insert(id, in);
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "district_exists", "A district with this name exists in the city");
        }
        districtRows.audit(actor, "geo_district.create", id);
        return districtRows.get(id);
    }

    @Transactional
    public District updateDistrict(Jwt actor, UUID id, DistrictInput in) {
        int n;
        try {
            n = districtRows.update(id, in);
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "district_exists", "A district with this name exists in the city");
        }
        if (n == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "district_not_found", "District not found in this city");
        }
        districtRows.audit(actor, "geo_district.update", id);
        return districtRows.get(id);
    }

    // ---- zones --------------------------------------------------------------------------------------------------

    @Transactional(readOnly = true)
    public ZonePage zones(String city, String status, String q, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        if (status != null && !status.isEmpty() && !status.equals("active") && !status.equals("inactive")) {
            throw ControlQuery.invalid("Unknown status");
        }
        String st = status == null || status.isEmpty() ? null : status;
        String c = ControlQuery.blankToNull(city);
        String text = ControlQuery.text(q);
        List<Zone> items = zoneRows.list(c, st, text, limit, offset);
        long[] counts = zoneRows.counts(c, text);
        long total = st == null ? counts[0] : "active".equals(st) ? counts[1] : counts[2];
        return new ZonePage(total, counts[1], counts[2], items);
    }

    @Transactional(readOnly = true)
    public Zone getZone(UUID id) {
        return zoneRows.find(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "zone_not_found", "Zone not found"));
    }

    @Transactional
    public Zone createZone(Jwt actor, ZoneInput in) {
        UUID id = UUID.randomUUID();
        BigDecimal area = validate(in);
        try {
            zoneRows.insert(id, in, area);
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "zone_exists", "A zone with this name exists in the city");
        }
        zoneRows.link(id, in);
        zoneRows.audit(actor, "geo_zone.create", id);
        return getZone(id);
    }

    @Transactional
    public Zone updateZone(Jwt actor, UUID id, ZoneInput in) {
        String city = zoneRows.lockCity(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "zone_not_found", "Zone not found"));
        if (!city.equals(in.city())) {
            throw unprocessable("city_immutable", "A zone cannot move to another city");
        }
        BigDecimal area = validate(in);
        try {
            zoneRows.update(id, in, area);
        } catch (DuplicateKeyException dup) {
            throw new ApiException(HttpStatus.CONFLICT, "zone_exists", "A zone with this name exists in the city");
        }
        zoneRows.unlink(id);
        zoneRows.link(id, in);
        zoneRows.audit(actor, "geo_zone.update", id);
        return getZone(id);
    }

    private BigDecimal validate(ZoneInput in) {
        requireCity(in.city());
        List<double[]> poly = in.polygon().stream().map(v -> new double[]{v.lat(), v.lon()}).toList();
        String problem = ZoneGeometry.problem(poly);
        if (problem != null) {
            throw unprocessable("invalid_polygon", problem);
        }
        boolean all = in.allCategories() == null || in.allCategories();
        if (!all && (in.categoryIds() == null || in.categoryIds().isEmpty())) {
            throw unprocessable("categories_required", "Choose at least one category or serve all categories");
        }
        checkMembers(in);
        return BigDecimal.valueOf(ZoneGeometry.areaKm2(poly)).setScale(2, RoundingMode.HALF_UP).max(new BigDecimal("0.01"));
    }

    private void checkMembers(ZoneInput in) {
        Set<UUID> seen = new HashSet<>();
        for (var d : in.districts() == null ? List.<ZoneDistrictLink>of() : in.districts()) {
            if (!seen.add(d.districtId())) {
                throw unprocessable("duplicate_district", "A district appears once");
            }
            if (!zoneRows.districtInCity(d.districtId(), in.city())) {
                throw unprocessable("invalid_district", "Unknown district for this city");
            }
        }
        Set<UUID> cats = new HashSet<>();
        for (UUID c : in.categoryIds() == null ? List.<UUID>of() : in.categoryIds()) {
            if (!cats.add(c) || !zoneRows.categoryExists(c)) {
                throw unprocessable("invalid_category", "Unknown or repeated category");
            }
        }
    }
}
