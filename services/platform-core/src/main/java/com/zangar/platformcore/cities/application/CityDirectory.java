package com.zangar.platformcore.cities.application;

import com.zangar.globaldata.Json;
import com.zangar.globaldata.hub.StateStreams;
import com.zangar.platformcore.cities.domain.City;
import com.zangar.platformcore.cities.domain.CityRecord;
import com.zangar.platformcore.cities.domain.Region;
import com.zangar.platformcore.cities.infrastructure.CityRepository;
import com.zangar.platformcore.web.ApiException;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.node.ObjectNode;

/** The city directory: every change is stored, audited and published in one transaction. */
@Service
@ConditionalOnProperty(name = "zangar.core.cities.enabled", havingValue = "true")
public class CityDirectory {
    static final String STREAM = "cities";
    static final String STATE_TYPE = "cities.city.state";
    private final CityRepository cities;
    private final StateStreams streams;

    CityDirectory(CityRepository cities, StateStreams streams) {
        this.cities = cities;
        this.streams = streams;
    }

    public List<CityRecord> list() {
        return cities.findAll();
    }

    public CityRecord get(UUID id) {
        return cities.find(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "not_found",
                "Resource not found"));
    }

    public List<Region> regions() {
        return cities.regions();
    }

    public List<Map<String, Object>> history(UUID id) {
        return cities.auditOf(id);
    }

    @Transactional
    public CityRecord create(String actor, String slug, City.Details details) {
        if (!City.validSlug(slug)) {
            throw invalid("slug");
        }
        cities.lock();
        validate(details);
        CityRecord existing = cities.find(City.idOf(slug)).orElse(null);
        if (existing != null && !existing.withdrawn()) {
            throw new ApiException(HttpStatus.CONFLICT, "city_exists", "The city already exists");
        }
        CityRecord record = new CityRecord(new City(City.idOf(slug), slug, details), CityRecord.CONTROL, false,
                existing == null ? 1 : existing.version() + 1);
        write(actor, "city.create", record);
        return record;
    }

    /** {@code version} is the one the operator has read; an outdated one is refused. */
    @Transactional
    public CityRecord update(String actor, UUID id, int version, City.Details details) {
        cities.lock();
        validate(details);
        CityRecord current = get(id);
        if (current.version() != version || current.withdrawn()) {
            throw stale();
        }
        if (current.city().details().equals(details) && current.managedBy().equals(CityRecord.CONTROL)) {
            return current;
        }
        CityRecord record = new CityRecord(new City(id, current.city().slug(), details), CityRecord.CONTROL, false,
                version + 1);
        write(actor, "city.update", record);
        return record;
    }

    @Transactional
    public Region createRegion(String actor, Region draft) {
        cities.lock();
        validate(draft);
        if (cities.regionExists(draft.countryCode(), draft.code())) {
            throw new ApiException(HttpStatus.CONFLICT, "region_exists", "The region already exists");
        }
        Region region = new Region(UUID.randomUUID(), draft.countryCode(), draft.code(), draft.nameRu(),
                draft.nameKk(), draft.nameEn(), 1);
        cities.save(region);
        cities.audit(actor, "region.create", region.id(), 1);
        return region;
    }

    /** Renames a region and republishes its cities. Country and code are fixed. */
    @Transactional
    public Region renameRegion(String actor, UUID id, Region changes) {
        cities.lock();
        Region current = cities.region(id).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "not_found",
                "Resource not found"));
        if (current.version() != changes.version()) {
            throw stale();
        }
        Region region = new Region(id, current.countryCode(), current.code(), changes.nameRu(), changes.nameKk(),
                changes.nameEn(), current.version() + 1);
        validate(region);
        cities.save(region);
        cities.audit(actor, "region.update", id, region.version());
        cities.inRegion(id).forEach(this::publish);
        return region;
    }

    /** Stores, audits and publishes. The caller holds the module lock. */
    void write(String actor, String action, CityRecord record) {
        cities.save(record);
        cities.audit(actor, action, record.city().id(), record.version());
        if (record.withdrawn()) {
            streams.erase(STREAM, STATE_TYPE, "city", record.city().id().toString());
        } else {
            publish(record);
        }
    }

    private void publish(CityRecord record) {
        City city = record.city();
        City.Details d = city.details();
        ObjectNode payload = Json.MAPPER.valueToTree(d);
        payload.put("slug", city.slug());
        if (d.regionId() != null) {
            Region region = cities.region(d.regionId()).orElseThrow();
            payload.set("region", Json.MAPPER.valueToTree(region));
        }
        streams.publish(new StateStreams.State(STREAM, STATE_TYPE, 1, "city", city.id().toString(), city.id(),
                payload));
    }

    private void validate(City.Details details) {
        String field = details.invalidField();
        if (field != null) {
            throw invalid(field);
        }
        if (details.regionId() != null && cities.region(details.regionId()).isEmpty()) {
            throw invalid("regionId");
        }
    }

    private static void validate(Region r) {
        if (r.countryCode() == null || !r.countryCode().matches("[A-Z]{2}")
                || r.code() == null || !r.code().matches("[a-z][a-z0-9-]{1,39}")
                || !named(r.nameRu()) || !named(r.nameKk()) || !named(r.nameEn())) {
            throw invalid("region");
        }
    }

    private static boolean named(String name) {
        return name != null && !name.isBlank() && name.length() <= 80;
    }

    private static ApiException invalid(String field) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid field: " + field);
    }

    private static ApiException stale() {
        return new ApiException(HttpStatus.CONFLICT, "stale_version", "The record was changed; read it again");
    }
}
