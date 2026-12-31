package com.zangar.beauty.notifications.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.notifications.domain.Device;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class DeviceRepository {
    private final Shards shards;
    private final JdbcClient db;

    DeviceRepository(JdbcClient db, Shards shards) {
        this.shards = shards;
        this.db = db;
    }

    /** One registration. */
    public record Key(String app, UUID installationId) { }

    public boolean isActivePartnerMember(String subject) {
        return linked("SELECT m.city_id FROM partner_member m JOIN partner p ON p.id=m.partner_id AND p.active "
                + "WHERE m.subject=?", subject);
    }

    public boolean isActiveSpecialist(String subject) {
        return linked("SELECT city_id FROM specialist WHERE subject=? AND active AND NOT restricted", subject);
    }

    /** The membership can be on any shard. */
    private boolean linked(String cityQuery, String subject) {
        if (shards.several()) {
            return shards.find(cityQuery, subject).isPresent();
        }
        return db.sql("SELECT EXISTS(" + cityQuery + ")").param(subject).query(Boolean.class).single();
    }

    /** Rebinding a token or installation to another subject destroys the previous account's pending deliveries. */
    public java.util.List<Key> removeOtherBindings(String subject, Device d) {
        return db.sql("""
                DELETE FROM notification_device WHERE (token=? OR (app=? AND installation_id=?))
                AND (subject<>? OR app<>? OR installation_id<>?) RETURNING app, installation_id
                """).params(d.token(), d.app(), d.installationId(), subject, d.app(), d.installationId())
                .query((rs, i) -> new Key(rs.getString(1), rs.getObject(2, UUID.class))).list();
    }

    /** Returns zero when the installation was concurrently bound to another subject. */
    public int upsert(String subject, Device d) {
        return db.sql("""
                INSERT INTO notification_device(id,subject,app,installation_id,token,locale) VALUES (?,?,?,?,?,?)
                ON CONFLICT(app,installation_id) DO UPDATE SET token=excluded.token,locale=excluded.locale,updated_at=now()
                WHERE notification_device.subject=excluded.subject
                """).params(UUID.randomUUID(), subject, d.app(), d.installationId(), d.token(), d.locale()).update();
    }

    /** False when the subject had no such registration. */
    public boolean delete(String subject, String app, UUID installationId) {
        return db.sql("DELETE FROM notification_device WHERE subject=? AND app=? AND installation_id=?")
                .params(subject, app, installationId).update() > 0;
    }

    public Optional<Boolean> pushEnabled(String subject, String app) {
        return db.sql("SELECT push_enabled FROM notification_preference WHERE subject=? AND app=?")
                .params(subject, app).query(Boolean.class).optional();
    }

    public void savePreference(String subject, String app, boolean pushEnabled) {
        db.sql("""
                INSERT INTO notification_preference(subject,app,push_enabled) VALUES(?,?,?)
                ON CONFLICT(subject,app) DO UPDATE SET push_enabled=excluded.push_enabled,updated_at=now()
                """).params(subject, app, pushEnabled).update();
    }
}
