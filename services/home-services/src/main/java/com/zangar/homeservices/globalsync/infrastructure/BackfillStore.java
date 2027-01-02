package com.zangar.homeservices.globalsync.infrastructure;

import java.time.Duration;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Progress of the backfill and the outcome of the last comparison with the platform. */
@Repository
public class BackfillStore {
    public record Comparison(long localCount, String checksum, long missing, long different, long extra, long erased) { }

    public record City(String content, boolean missing, boolean different) { }

    private final JdbcClient db;

    BackfillStore(JdbcClient db) {
        this.db = db;
    }

    /** Where to go on, locked until the transaction ends; empty when the backfill of this kind is finished. */
    public Optional<String> resume(String kind) {
        db.sql("INSERT INTO global_backfill (kind) VALUES (?) ON CONFLICT DO NOTHING").param(kind).update();
        return db.sql("SELECT after_id FROM global_backfill WHERE kind = ? AND NOT done FOR UPDATE").param(kind)
                .query(String.class).optional();
    }

    public void advance(String kind, String after, int sent, boolean done) {
        db.sql("UPDATE global_backfill SET after_id = ?, sent = sent + ?, done = ? WHERE kind = ?")
                .params(after, sent, done, kind).update();
    }

    public boolean due(String kind, Duration interval) {
        return !db.sql("SELECT EXISTS (SELECT 1 FROM global_reconciliation WHERE kind = ? AND checked_at > "
                        + "clock_timestamp() - ? * interval '1 millisecond')").params(kind, interval.toMillis())
                .query(Boolean.class).single();
    }

    public void compared(String kind, Comparison c) {
        db.sql("""
                INSERT INTO global_reconciliation (kind, local_count, checksum, missing, different, extra, erased)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (kind) DO UPDATE SET local_count = excluded.local_count, checksum = excluded.checksum,
                    missing = excluded.missing, different = excluded.different, extra = excluded.extra,
                    erased = excluded.erased, checked_at = clock_timestamp()""")
                .params(kind, c.localCount(), c.checksum(), c.missing(), c.different(), c.extra(), c.erased())
                .update();
    }

    public boolean companyPublished(String profileId) {
        return db.sql("SELECT EXISTS (SELECT 1 FROM global_company c, jsonb_array_elements(c.profiles) p "
                        + "WHERE p->>'domain' = 'home' AND p->>'profileId' = ?)").param(profileId)
                .query(Boolean.class).single();
    }

    /** Every local city with how the published one compares. */
    public List<City> cities() {
        return db.sql("""
                SELECT concat_ws(E'\\n', c.slug, c.name_ru, c.name_kk, c.name_en, c.active) AS content,
                       g.id IS NULL AS missing,
                       g.id IS NOT NULL AND (g.name_ru, g.name_kk, g.name_en, g.active)
                           IS DISTINCT FROM (c.name_ru, c.name_kk, c.name_en, c.active) AS different
                FROM city c LEFT JOIN global_city g ON g.id = c.id ORDER BY c.slug COLLATE "C\"""")
                .query((rs, i) -> new City(rs.getString("content"), rs.getBoolean("missing"),
                        rs.getBoolean("different"))).list();
    }

    public long unknownCities() {
        return db.sql("SELECT count(*) FROM global_city g WHERE NOT EXISTS (SELECT 1 FROM city c WHERE c.id = g.id)")
                .query(Long.class).single();
    }
}
