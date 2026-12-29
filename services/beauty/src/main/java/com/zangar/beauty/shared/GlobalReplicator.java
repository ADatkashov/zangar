package com.zangar.beauty.shared;

import java.time.OffsetDateTime;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.jdbc.datasource.DataSourceTransactionManager;
import org.springframework.scheduling.annotation.EnableScheduling;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Push devices and preferences are written on the primary shard only, but every shard reads them in its own SQL (the
 * push trigger, reminders, delivery). This keeps a copy on each other shard: after every device write, periodically,
 * and before a shard's deliveries. Reference tables need no copy job: migrations fill them identically everywhere.
 */
@Component
@EnableScheduling
public class GlobalReplicator {
    private static final Logger LOG = LoggerFactory.getLogger(GlobalReplicator.class);

    private final Shards shards;

    GlobalReplicator(Shards shards) {
        this.shards = shards;
    }

    private record Device(UUID id, String subject, String app, UUID installation, String platform, String token,
                          String locale, OffsetDateTime updatedAt) {
        boolean sameBinding(Device other) {
            return subject.equals(other.subject) && app.equals(other.app) && installation.equals(other.installation);
        }
    }

    private record Owner(String subject, String app) { }

    @Scheduled(initialDelayString = "${zangar.routing.replication:PT15S}",
            fixedDelayString = "${zangar.routing.replication:PT15S}")
    public void replicate() {
        if (!shards.several()) {
            return;
        }
        for (String code : shards.codes()) {
            try {
                replicate(code);
            } catch (RuntimeException e) {
                LOG.warn("replication of global tables failed: shard={} error={}", code, e.getClass().getSimpleName());
            }
        }
    }

    /** Makes one shard's copy equal to the primary; does nothing for the primary itself. */
    public void replicate(String code) {
        if (!shards.several() || code.equals(shards.primary())) {
            return;
        }
        var target = shards.side(code);
        JdbcClient to = JdbcClient.create(target);
        new TransactionTemplate(new DataSourceTransactionManager(target)).executeWithoutResult(tx -> {
            // Locked before the primary is read, so a slower run cannot put older rows back.
            to.sql("SELECT pg_advisory_xact_lock(hashtextextended('beauty.replica', 0))").query((rs, i) -> 0).list();
            JdbcClient from = shards.client(shards.primary());
            devices(from, to);
            preferences(from, to);
        });
    }

    private static void devices(JdbcClient from, JdbcClient to) {
        Map<UUID, Device> wanted = devices(from);
        Map<UUID, Device> present = devices(to);
        // Removals first, so that a token or installation is free again. Removing a device drops its queued pushes.
        present.values().stream()
                .filter(d -> !wanted.containsKey(d.id()) || !wanted.get(d.id()).sameBinding(d))
                .toList().forEach(d -> {
                    to.sql("DELETE FROM notification_device WHERE id = ?").param(d.id()).update();
                    present.remove(d.id());
                });
        for (Device d : wanted.values()) {
            Device old = present.get(d.id());
            if (old == null) {
                to.sql("INSERT INTO notification_device (id, subject, app, installation_id, platform, token, locale, "
                                + "updated_at) VALUES (?, ?, ?, ?, ?, ?, ?, ?)")
                        .params(d.id(), d.subject(), d.app(), d.installation(), d.platform(), d.token(), d.locale(),
                                d.updatedAt()).update();
            } else if (!old.equals(d)) {
                to.sql("UPDATE notification_device SET token = ?, locale = ?, updated_at = ? WHERE id = ?")
                        .params(d.token(), d.locale(), d.updatedAt(), d.id()).update();
            }
        }
    }

    private static Map<UUID, Device> devices(JdbcClient client) {
        Map<UUID, Device> result = new LinkedHashMap<>();
        client.sql("SELECT id, subject, app, installation_id, platform, token, locale, updated_at "
                        + "FROM notification_device ORDER BY id")
                .query((rs, i) -> new Device(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3),
                        rs.getObject(4, UUID.class), rs.getString(5), rs.getString(6), rs.getString(7),
                        rs.getObject(8, OffsetDateTime.class)))
                .list().forEach(d -> result.put(d.id(), d));
        return result;
    }

    private static void preferences(JdbcClient from, JdbcClient to) {
        Map<Owner, Boolean> wanted = preferences(from);
        Map<Owner, Boolean> present = preferences(to);
        present.keySet().stream().filter(owner -> !wanted.containsKey(owner)).toList()
                .forEach(owner -> to.sql("DELETE FROM notification_preference WHERE subject = ? AND app = ?")
                        .params(owner.subject(), owner.app()).update());
        wanted.forEach((owner, enabled) -> {
            if (!enabled.equals(present.get(owner))) {
                to.sql("INSERT INTO notification_preference (subject, app, push_enabled) VALUES (?, ?, ?) "
                                + "ON CONFLICT (subject, app) DO UPDATE SET push_enabled = excluded.push_enabled, "
                                + "updated_at = now()")
                        .params(List.of(owner.subject(), owner.app(), enabled)).update();
            }
        });
    }

    private static Map<Owner, Boolean> preferences(JdbcClient client) {
        Map<Owner, Boolean> result = new LinkedHashMap<>();
        client.sql("SELECT subject, app, push_enabled FROM notification_preference")
                .query((rs, i) -> Map.entry(new Owner(rs.getString(1), rs.getString(2)), rs.getBoolean(3)))
                .list().forEach(e -> result.put(e.getKey(), e.getValue()));
        return result;
    }
}
