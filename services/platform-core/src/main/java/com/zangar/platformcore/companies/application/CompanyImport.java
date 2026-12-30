package com.zangar.platformcore.companies.application;

import com.zangar.platformcore.companies.domain.Profile;
import com.zangar.platformcore.companies.domain.ProfileData;
import com.zangar.platformcore.companies.infrastructure.CompanyImportRepository;
import com.zangar.platformcore.companies.infrastructure.CompanyRepository;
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
 * Backfill of profiles from a domain export (resources/import). Idempotent; reconciled by row count and checksum
 * before anything is committed; reversible per batch. Erased profiles stay erased and profiles the domain already
 * reports over the channel are not overwritten. Every new profile gets its own company: no matching of any kind.
 */
@Service
@ConditionalOnProperty(name = "zangar.core.companies.enabled", havingValue = "true")
public class CompanyImport {
    public static final int MAX_ROWS = 1000;
    private final CompanyRepository companies;
    private final CompanyImportRepository imports;
    private final CompanyProfiles profiles;

    CompanyImport(CompanyRepository companies, CompanyImportRepository imports, CompanyProfiles profiles) {
        this.companies = companies;
        this.imports = imports;
        this.profiles = profiles;
    }

    public record Row(UUID id, String name, String citySlug, boolean active, List<String> members) {
        ProfileData data() {
            return new ProfileData(name, citySlug, active, members);
        }
    }

    public record Export(String source, int count, String checksum, List<Row> rows) { }

    public record Report(UUID importId, int rows, int created, int updated, int unchanged, int kept, int erased,
            String checksum) { }

    public record Difference(int rows, int matching, List<UUID> missing, List<UUID> different, List<UUID> erased) { }

    public record Rollback(int reverted, int kept) { }

    @Transactional
    public Report apply(String actor, Export export) {
        verified(export);
        companies.lock();
        UUID id = UUID.randomUUID();
        imports.start(id, export.source(), export.count(), export.checksum(), actor);
        Map<Outcome, Integer> counts = new EnumMap<>(Outcome.class);
        List<Row> applied = new ArrayList<>();
        for (Row row : export.rows()) {
            Outcome outcome = applyRow(export.source(), id, row);
            counts.merge(outcome, 1, Integer::sum);
            if (outcome != Outcome.KEPT && outcome != Outcome.ERASED) {
                applied.add(row);
            }
        }
        reconcile(export.source(), applied);
        return new Report(id, export.count(), counts.getOrDefault(Outcome.CREATED, 0),
                counts.getOrDefault(Outcome.UPDATED, 0), counts.getOrDefault(Outcome.UNCHANGED, 0),
                counts.getOrDefault(Outcome.KEPT, 0), counts.getOrDefault(Outcome.ERASED, 0), export.checksum());
    }

    private enum Outcome { CREATED, UPDATED, UNCHANGED, KEPT, ERASED }

    private Outcome applyRow(String source, UUID importId, Row row) {
        Profile current = companies.profile(source, row.id()).orElse(null);
        if (current != null && current.state() == Profile.State.ERASED) {
            return Outcome.ERASED;
        }
        if (current != null && current.state() == Profile.State.LIVE && current.data().equals(row.data())) {
            return Outcome.UNCHANGED;
        }
        if (current != null && current.synced()) {
            return Outcome.KEPT;
        }
        boolean isNew = current == null || current.state() == Profile.State.WITHDRAWN;
        save(source, importId, row, current, isNew);
        return isNew ? Outcome.CREATED : Outcome.UPDATED;
    }

    /** Compares the platform with an export without writing. */
    public Difference verify(Export export) {
        verified(export);
        List<UUID> missing = new ArrayList<>();
        List<UUID> different = new ArrayList<>();
        List<UUID> erased = new ArrayList<>();
        for (Row row : export.rows()) {
            Profile current = companies.profile(export.source(), row.id()).orElse(null);
            if (current != null && current.state() == Profile.State.ERASED) {
                erased.add(row.id());
            } else if (current == null || current.state() == Profile.State.WITHDRAWN) {
                missing.add(row.id());
            } else if (!current.data().equals(row.data())) {
                different.add(row.id());
            }
        }
        int matching = export.count() - missing.size() - different.size() - erased.size();
        return new Difference(export.count(), matching, missing, different, erased);
    }

    /** Restores what the batch replaced. A profile changed since then, including by a link, is left as it is. */
    @Transactional
    public Rollback rollback(String actor, UUID importId) {
        companies.lock();
        CompanyImportRepository.Batch batch = imports.find(importId).orElseThrow(() -> new ApiException(
                HttpStatus.NOT_FOUND, "not_found", "Resource not found"));
        if (batch.status().equals("ROLLED_BACK")) {
            return new Rollback(0, 0);
        }
        int reverted = 0;
        int kept = 0;
        for (CompanyImportRepository.Item item : imports.items(importId)) {
            Profile current = companies.profile(batch.source(), item.profileId()).orElseThrow();
            // Changed or confirmed by the domain since the import: the batch no longer owns it.
            if (current.version() != item.versionAfter() || current.synced()
                    || !item.created() && item.previous() == null) {
                kept++;
                continue;
            }
            if (item.created()) {
                profiles.remove(current, Profile.State.WITHDRAWN);
            } else {
                profiles.write(current.domain(), current.profileId(), item.previous(), current, false);
            }
            companies.audit(actor, "company.import_rollback", current.companyId(), null, current.domain(),
                    current.profileId(), null);
            reverted++;
        }
        imports.rolledBack(importId);
        return new Rollback(reverted, kept);
    }

    private void save(String source, UUID importId, Row row, Profile current, boolean isNew) {
        Profile written = profiles.write(source, row.id(), row.data(), current, false);
        imports.add(importId, source, new CompanyImportRepository.Item(row.id(), isNew,
                isNew ? null : current.data(), written.version()));
    }

    /** What was stored must read back with the checksum of the export; otherwise the transaction is rolled back. */
    private void reconcile(String source, List<Row> applied) {
        String expected = Checksum.of(applied.stream().map(r -> Profile.checksumRow(r.id(), r.data())).toList());
        String stored = Checksum.of(applied.stream().map(r -> Profile.checksumRow(r.id(),
                companies.profile(source, r.id()).orElseThrow().data())).toList());
        if (!expected.equals(stored)) {
            throw new ApiException(HttpStatus.CONFLICT, "reconciliation_failed", "Stored rows differ from the export");
        }
    }

    private static void verified(Export export) {
        if (export == null || export.rows() == null || export.source() == null
                || !Profile.DOMAINS.contains(export.source()) || export.rows().size() > MAX_ROWS
                || export.rows().stream().anyMatch(r -> r == null || r.id() == null || !r.data().valid())) {
            throw invalid("export");
        }
        if (export.rows().size() != export.count()
                || export.rows().stream().map(Row::id).distinct().count() != export.count()
                || !Checksum.of(export.rows().stream().map(r -> Profile.checksumRow(r.id(), r.data())).toList())
                        .equals(export.checksum())) {
            throw invalid("count or checksum");
        }
    }

    private static ApiException invalid(String what) {
        return new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid " + what);
    }
}
