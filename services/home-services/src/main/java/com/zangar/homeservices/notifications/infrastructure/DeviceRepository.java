package com.zangar.homeservices.notifications.infrastructure;

import java.util.List;
import com.zangar.homeservices.notifications.application.DeviceModels.Device;
import com.zangar.homeservices.notifications.application.DeviceModels.Preferences;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Push devices and notification preferences. */
@Repository
public class DeviceRepository {
    private static final String PREF_COLUMNS = "push_enabled,hide_details,orders_enabled,reminders_enabled,support_enabled";

    private final JdbcClient db;

    DeviceRepository(JdbcClient db) { this.db = db; }

    public boolean isPartnerMember(String subject) {
        return linked("SELECT EXISTS(SELECT 1 FROM partner_member WHERE subject=?)", subject);
    }

    public boolean isWorkingSpecialist(String subject) {
        return linked("SELECT EXISTS(SELECT 1 FROM specialist WHERE subject=? AND active AND NOT restricted)", subject);
    }

    private boolean linked(String sql, String subject) {
        return db.sql(sql).param(subject).query(Boolean.class).single();
    }

    /** {@code changed}: rows written, 0 when the installation belongs to another account. {@code removed}: record ids. */
    public record Registration(int changed, List<String> removed) { }

    public Registration register(String subject, Device d) {
        // Rebinding destroys pending deliveries for the previous account. Rotation preserves the queue.
        List<String> removed = db.sql("""
                DELETE FROM notification_device WHERE (token=? OR (app=? AND installation_id=?))
                AND (subject<>? OR app<>? OR installation_id<>?) RETURNING app || ':' || installation_id
                """).params(d.token(), d.app(), d.installationId(), subject, d.app(), d.installationId())
                .query(String.class).list();
        int changed = db.sql("""
                INSERT INTO notification_device(id,subject,app,installation_id,platform,token,locale) VALUES (?,?,?,?,?,?,?)
                ON CONFLICT(app,installation_id) DO UPDATE SET platform=excluded.platform,token=excluded.token,
                  locale=excluded.locale,updated_at=now()
                WHERE notification_device.subject=excluded.subject
                """).params(UUID.randomUUID(),subject,d.app(),d.installationId(),d.platform(),d.token(),d.locale()).update();
        return new Registration(changed, removed);
    }

    public void delete(String subject, String app, UUID installationId) {
        db.sql("DELETE FROM notification_device WHERE subject=? AND app=? AND installation_id=?")
                .params(subject,app,installationId).update();
    }

    private static Preferences prefs(java.sql.ResultSet r) throws java.sql.SQLException {
        return new Preferences(r.getBoolean(1), r.getBoolean(2), r.getBoolean(3), r.getBoolean(4), r.getBoolean(5));
    }

    /** The settings in force: the stored ones, narrowed by an opt-out the platform published. */
    public Optional<Preferences> preferences(String subject, String app) {
        return db.sql("SELECT " + PREF_COLUMNS + " FROM notification_preference WHERE subject=? AND app=?")
                .params(subject,app).query((r,i) -> prefs(r)).optional();
    }

    public Preferences restricted(String subject, String app, Preferences p) {
        return db.sql("""
                SELECT ? AND home_notification_allowed(?, ?, 'push'),
                       ? OR NOT home_notification_allowed(?, ?, 'details'),
                       ? AND home_notification_allowed(?, ?, 'orders'),
                       ? AND home_notification_allowed(?, ?, 'reminders'),
                       ? AND home_notification_allowed(?, ?, 'support')""")
                .params(p.pushEnabled(), subject, app, p.hideDetails(), subject, app, p.ordersEnabled(), subject, app,
                        p.remindersEnabled(), subject, app, p.supportEnabled(), subject, app)
                .query((r,i) -> prefs(r)).single();
    }

    /** The person allowed a setting here. */
    public void lift(String subject, String app, String setting) {
        db.sql("SELECT home_restriction_lift(?, 'notification', ?, ?)").params(subject, app, setting).query(rs -> { });
    }

    public Preferences savePreferences(String subject, String app, Preferences p) {
        return db.sql("""
                INSERT INTO notification_preference(subject,app,push_enabled,hide_details,orders_enabled,reminders_enabled,support_enabled)
                VALUES(:s,:a,coalesce(:push,true),coalesce(:hide,false),coalesce(:orders,true),coalesce(:rem,true),coalesce(:sup,true))
                ON CONFLICT(subject,app) DO UPDATE SET
                  push_enabled=coalesce(:push,notification_preference.push_enabled),
                  hide_details=coalesce(:hide,notification_preference.hide_details),
                  orders_enabled=coalesce(:orders,notification_preference.orders_enabled),
                  reminders_enabled=coalesce(:rem,notification_preference.reminders_enabled),
                  support_enabled=coalesce(:sup,notification_preference.support_enabled),updated_at=now()
                """ + " RETURNING " + PREF_COLUMNS)
                .param("s",subject).param("a",app).param("push",p.pushEnabled(),java.sql.Types.BOOLEAN)
                .param("hide",p.hideDetails(),java.sql.Types.BOOLEAN).param("orders",p.ordersEnabled(),java.sql.Types.BOOLEAN)
                .param("rem",p.remindersEnabled(),java.sql.Types.BOOLEAN).param("sup",p.supportEnabled(),java.sql.Types.BOOLEAN)
                .query((r,i) -> prefs(r)).single();
    }
}
