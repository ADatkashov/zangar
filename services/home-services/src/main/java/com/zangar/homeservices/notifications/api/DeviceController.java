package com.zangar.homeservices.notifications.api;

import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/v1/notifications")
class DeviceController {
    private final JdbcClient db;
    DeviceController(JdbcClient db) { this.db = db; }

    record Device(String app, UUID installationId, String platform, String token, String locale) {
        @Override public String toString() { return "Device[redacted]"; }
    }
    record Preferences(Boolean pushEnabled, Boolean hideDetails, Boolean ordersEnabled, Boolean remindersEnabled,
                       Boolean supportEnabled) {}

    private String owner(Authentication auth, String app, boolean requireMembership) {
        Jwt jwt = (Jwt) auth.getPrincipal();
        String subject = jwt.getSubject();
        String role = "client".equals(app) ? "consumer" : app;
        if (app == null || !app.matches("client|business|pro|control")
                || !("zangar-" + app).equals(jwt.getClaimAsString("azp"))
                || auth.getAuthorities().stream().noneMatch(a -> a.getAuthority().equals("ROLE_" + role))
                || ("control".equals(app) && !jwt.getAudience().contains("zangar-control-api"))
                || (requireMembership && "business".equals(app) && !linked("SELECT EXISTS(SELECT 1 FROM partner_member WHERE subject=?)", subject))
                || (requireMembership && "pro".equals(app) && !linked("SELECT EXISTS(SELECT 1 FROM specialist WHERE subject=? AND active AND NOT restricted)", subject))) {
            throw new ApiException(HttpStatus.FORBIDDEN, "invalid_app", "Application access denied");
        }
        return subject;
    }

    private boolean linked(String sql, String subject) {
        return db.sql(sql).param(subject).query(Boolean.class).single();
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @PutMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    void register(Authentication auth, @RequestBody Device d) {
        String subject = owner(auth, d.app(), true);
        if (d.installationId() == null || !("android".equals(d.platform()) || "ios".equals(d.platform())) || d.locale() == null
                || !d.locale().matches("ru|kk|en") || d.token() == null || !d.token().matches("[A-Za-z0-9_:.\\-]{20,2048}"))
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_device", "Invalid device");
        // Rebinding destroys pending deliveries for the previous account. Rotation preserves the queue.
        db.sql("""
                DELETE FROM notification_device WHERE (token=? OR (app=? AND installation_id=?))
                AND (subject<>? OR app<>? OR installation_id<>?)
                """).params(d.token(), d.app(), d.installationId(), subject, d.app(), d.installationId()).update();
        int changed = db.sql("""
                INSERT INTO notification_device(id,subject,app,installation_id,platform,token,locale) VALUES (?,?,?,?,?,?,?)
                ON CONFLICT(app,installation_id) DO UPDATE SET platform=excluded.platform,token=excluded.token,
                  locale=excluded.locale,updated_at=now()
                WHERE notification_device.subject=excluded.subject
                """).params(UUID.randomUUID(),subject,d.app(),d.installationId(),d.platform(),d.token(),d.locale()).update();
        if (changed == 0) throw new ApiException(HttpStatus.CONFLICT, "device_changed", "Retry registration");
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @DeleteMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void revoke(Authentication auth, @RequestParam String app, @RequestParam UUID installationId) {
        db.sql("DELETE FROM notification_device WHERE subject=? AND app=? AND installation_id=?")
                .params(owner(auth,app,false),app,installationId).update();
    }

    private static final String PREF_COLUMNS = "push_enabled,hide_details,orders_enabled,reminders_enabled,support_enabled";

    private static Preferences prefs(java.sql.ResultSet r) throws java.sql.SQLException {
        return new Preferences(r.getBoolean(1), r.getBoolean(2), r.getBoolean(3), r.getBoolean(4), r.getBoolean(5));
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @GetMapping("/preferences")
    Preferences preferences(Authentication auth, @RequestParam String app) {
        return db.sql("SELECT " + PREF_COLUMNS + " FROM notification_preference WHERE subject=? AND app=?")
                .params(owner(auth,app,true),app).query((r,i) -> prefs(r)).optional()
                .orElse(new Preferences(true,false,true,true,true));
    }

    /** Partial update: only the fields that are present change; the stored settings are returned. */
    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro', 'ROLE_control')")
    @PutMapping("/preferences")
    Preferences update(Authentication auth, @RequestParam String app, @RequestBody Preferences p) {
        if (p.pushEnabled() == null && p.hideDetails() == null && p.ordersEnabled() == null
                && p.remindersEnabled() == null && p.supportEnabled() == null)
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_preference", "No preference given");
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
                .param("s",owner(auth,app,true)).param("a",app).param("push",p.pushEnabled(),java.sql.Types.BOOLEAN)
                .param("hide",p.hideDetails(),java.sql.Types.BOOLEAN).param("orders",p.ordersEnabled(),java.sql.Types.BOOLEAN)
                .param("rem",p.remindersEnabled(),java.sql.Types.BOOLEAN).param("sup",p.supportEnabled(),java.sql.Types.BOOLEAN)
                .query((r,i) -> prefs(r)).single();
    }
}
