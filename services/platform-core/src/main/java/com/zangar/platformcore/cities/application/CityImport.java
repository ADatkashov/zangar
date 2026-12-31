package com.zangar.platformcore.cities.application;

import com.zangar.platformcore.cities.domain.City;
import com.zangar.platformcore.cities.domain.CityRecord;
import com.zangar.platformcore.cities.infrastructure.CityImportRepository;
import com.zangar.platformcore.cities.infrastructure.CityRepository;
import com.zangar.platformcore.web.ApiException;
import com.zangar.platformcore.web.Checksum;
import java.util.ArrayList;
import java.util.EnumMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Backfill of the directory from a domain export (resources/import). Idempotent; reconciled by row count and checksum
 * before anything is committed; reversible per batch. A city edited in Control is never overwritten.
 */
@Service
@ConditionalOnProperty(name = "zangar.core.cities.enabled", havingValue = "true")
public class CityImport {
    public static final int MAX_ROWS = 1000;
    private final CityRepository cities;
    private final CityImportRepository imports;
    private final CityDirectory directory;

    CityImport(CityRepository cities, CityImportRepository imports, CityDirectory directory) {
        this.cities = cities;
        this.imports = imports;
        this.directory = directory;
    }

    public record Row(String slug, String nameRu, String nameKk, String nameEn, String timeZone, City.Point center,
            City.Bounds bounds, boolean active) {
        City city() {
            return new City(City.idOf(slug), slug,
                    new City.Details(null, nameRu, nameKk, nameEn, timeZone, center, bounds, active));
        }
    }

    public record Export(String source, int count, String checksum, List<Row> rows) { }

    public record Report(UUID importId, int rows, int created, int updated, int unchanged, int kept,
            String checksum) { }

    public record Difference(int rows, int matching, List<String> missing, List<String> different) { }

    public record Rollback(int reverted, int kept) { }

    @Transactional
    public Report apply(String actor, Export export) {
        List<City> incoming = verified(export);
        cities.lock();
        UUID id = UUID.randomUUID();
        imports.start(id, export.source(), export.count(), export.checksum(), actor);
        Map<Outcome, Integer> counts = new EnumMap<>(Outcome.class);
        List<City> applied = new ArrayList<>();
        for (City city : incoming) {
            Outcome outcome = applyCity(actor, id, city);
            counts.merge(outcome, 1, Integer::sum);
            if (outcome != Outcome.KEPT) {
                applied.add(city);
            }
        }
        reconcile(applied);
        return new Report(id, export.count(), counts.getOrDefault(Outcome.CREATED, 0),
                counts.getOrDefault(Outcome.UPDATED, 0), counts.getOrDefault(Outcome.UNCHANGED, 0),
                counts.getOrDefault(Outcome.KEPT, 0), export.checksum());
    }

    private enum Outcome { CREATED, UPDATED, UNCHANGED, KEPT }

    private Outcome applyCity(String actor, UUID importId, City city) {
        CityRecord current = cities.find(city.id()).orElse(null);
        if (current != null && !current.withdrawn() && same(current, city)) {
            return Outcome.UNCHANGED;
        }
        if (current != null && current.managedBy().equals(CityRecord.CONTROL)) {
            return Outcome.KEPT;
        }
        boolean isNew = current == null || current.withdrawn();
        save(actor, importId, city, current);
        return isNew ? Outcome.CREATED : Outcome.UPDATED;
    }

    /** Compares the registry with an export without writing. */
    public Difference verify(Export export) {
        List<String> missing = new ArrayList<>();
        List<String> different = new ArrayList<>();
        for (City city : verified(export)) {
            CityRecord current = cities.find(city.id()).orElse(null);
            if (current == null || current.withdrawn()) {
                missing.add(city.slug());
            } else if (!same(current, city)) {
                different.add(city.slug());
            }
        }
        return new Difference(export.count(), export.count() - missing.size() - different.size(), missing, different);
    }

    /** Restores what the batch replaced. A city changed since then is left as it is. */
    @Transactional
    public Rollback rollback(String actor, UUID importId) {
        cities.lock();
        String status = imports.status(importId).orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND,
                "not_found", "Resource not found"));
        if (status.equals("ROLLED_BACK")) {
            return new Rollback(0, 0);
        }
        int reverted = 0;
        int kept = 0;
        for (CityImportRepository.Item item : imports.items(importId)) {
            CityRecord current = cities.find(item.cityId()).orElseThrow();
            if (current.version() != item.versionAfter()) {
                kept++;
                continue;
            }
            City city = item.previous() == null ? current.city()
                    : new City(current.city().id(), current.city().slug(), item.previous());
            directory.write(actor, "city.import_rollback",
                    new CityRecord(city, CityRecord.IMPORT, item.previous() == null, current.version() + 1));
            reverted++;
        }
        imports.rolledBack(importId);
        return new Rollback(reverted, kept);
    }

    private void save(String actor, UUID importId, City city, CityRecord current) {
        City.Details details = city.details();
        if (current != null && !current.withdrawn()) {
            // The region is assigned in Control and is not part of an export.
            details = withRegion(details, current.city().details().regionId());
        }
        CityRecord record = new CityRecord(new City(city.id(), city.slug(), details), CityRecord.IMPORT, false,
                current == null ? 1 : current.version() + 1);
        directory.write(actor, "city.import", record);
        imports.add(importId, new CityImportRepository.Item(city.id(),
                current == null || current.withdrawn() ? null : current.city().details(), record.version()));
    }

    /** What was stored must read back with the checksum of the export; otherwise the transaction is rolled back. */
    private void reconcile(List<City> applied) {
        String expected = Checksum.of(applied.stream().map(City::checksumRow).toList());
        String stored = Checksum.of(applied.stream()
                .map(city -> cities.find(city.id()).orElseThrow().city().checksumRow()).toList());
        if (!expected.equals(stored)) {
            throw new ApiException(HttpStatus.CONFLICT, "reconciliation_failed", "Stored rows differ from the export");
        }
    }

    private static List<City> verified(Export export) {
        if (export == null || export.rows() == null || export.source() == null
                || !List.of("home", "beauty").contains(export.source()) || export.rows().size() > MAX_ROWS) {
            throw invalid("export");
        }
        List<City> incoming = export.rows().stream().map(row -> {
            if (row == null || !City.validSlug(row.slug()) || row.city().details().invalidField() != null) {
                throw invalid("rows");
            }
            return row.city();
        }).toList();
        if (incoming.size() != export.count() || incoming.stream().map(City::id).distinct().count() != incoming.size()
                || !Checksum.of(incoming.stream().map(City::checksumRow).toList()).equals(export.checksum())) {
            throw invalid("count or checksum");
        }
        return incoming;
    }

    private static boolean same(CityRecord current, City city) {
        return current.city().checksumRow().equals(city.checksumRow());
    }

    private static City.Details withRegion(City.Details d, UUID regionId) {
        return new City.Details(regionId, d.nameRu(), d.nameKk(), d.nameEn(), d.timeZone(), d.center(), d.bounds(),
                d.active());
    }

    private static ApiException invalid(String what) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid " + what);
    }
}
