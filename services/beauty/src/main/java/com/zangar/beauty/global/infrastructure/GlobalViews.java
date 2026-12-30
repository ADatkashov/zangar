package com.zangar.beauty.global.infrastructure;

import com.zangar.beauty.shared.Shards;
import java.util.Optional;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Repository;

/** Reads the local projections, which live on the primary shard. */
@Repository
@ConditionalOnProperty(name = "zangar.global.enabled", havingValue = "true")
@Profile("!migrate")
public class GlobalViews {
    public record City(String timeZone, boolean active) { }

    private final Shards shards;

    GlobalViews(Shards shards) {
        this.shards = shards;
    }

    /** True once the whole city stream has been read at least once and holds a city. */
    public boolean citiesReceived() {
        return shards.global().sql("SELECT EXISTS (SELECT 1 FROM global_sync_state WHERE stream = 'cities') "
                + "AND EXISTS (SELECT 1 FROM global_city)").query(Boolean.class).single();
    }

    public Optional<City> city(String slug) {
        return shards.global().sql("SELECT time_zone, active FROM global_city WHERE slug = ?").param(slug)
                .query((rs, i) -> new City(rs.getString(1), rs.getBoolean(2))).optional();
    }

    public boolean pushBlocked(String subject, String app, UUID deviceId) {
        return shards.global().sql("""
                        SELECT EXISTS (SELECT 1 FROM global_push_restriction WHERE subject = :s AND app = :a)
                            OR EXISTS (SELECT 1 FROM global_device_suppression g JOIN notification_device d
                                ON d.app = g.app AND d.installation_id = g.installation_id WHERE d.id = :d)""")
                .param("s", subject).param("a", app).param("d", deviceId).query(Boolean.class).single();
    }

    public void synced(String stream) {
        shards.global().sql("INSERT INTO global_sync_state (stream, synced_at) VALUES (?, clock_timestamp()) "
                + "ON CONFLICT (stream) DO UPDATE SET synced_at = excluded.synced_at").param(stream).update();
    }

    /** A new registration of this installation replaces whatever the platform said about the old one. */
    public void deviceRegistered(String app, UUID installationId) {
        shards.global().sql("DELETE FROM global_device_suppression WHERE app = ? AND installation_id = ?")
                .params(app, installationId).update();
    }
}
