package com.zangar.beauty.notifications;

import com.zangar.beauty.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

/** Beauty push devices. Separate storage and contract from Home Services; Beauty has no Control push. */
@RestController
@RequestMapping("/api/v1/notifications")
class DeviceController {
    private final JdbcClient db;
    DeviceController(JdbcClient db) { this.db = db; }

    record Device(String app, UUID installationId, String platform, String token, String locale) {
        @Override public String toString() { return "Device[redacted]"; }
    }
    record Preferences(Boolean pushEnabled) {}

    private String owner(Authentication auth, String app, boolean requireMembership) {
        Jwt jwt = (Jwt) auth.getPrincipal();
        String subject = jwt.getSubject();
        String role = "client".equals(app) ? "consumer" : app;
        if (app == null || !app.matches("client|business|pro")
                || !("zangar-" + app).equals(jwt.getClaimAsString("azp"))
                || auth.getAuthorities().stream().noneMatch(a -> a.getAuthority().equals("ROLE_" + role))
                || (requireMembership && "business".equals(app) && !linked("SELECT EXISTS(SELECT 1 FROM partner_member m JOIN partner p ON p.id=m.partner_id AND p.active WHERE m.subject=?)", subject))
                || (requireMembership && "pro".equals(app) && !linked("SELECT EXISTS(SELECT 1 FROM specialist WHERE subject=? AND active AND NOT restricted)", subject))) {
            throw new ApiException(HttpStatus.FORBIDDEN, "invalid_app", "Application access denied");
        }
        return subject;
    }

    private boolean linked(String sql, String subject) {
        return db.sql(sql).param(subject).query(Boolean.class).single();
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @PutMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    void register(Authentication auth, @RequestBody Device d) {
        String subject = owner(auth, d.app(), true);
        if (d.installationId() == null || !"android".equals(d.platform()) || d.locale() == null
                || !d.locale().matches("ru|kk|en") || d.token() == null || !d.token().matches("[A-Za-z0-9_:.\\-]{20,2048}"))
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_device", "Invalid device");
        // Rebinding a token or installation to another subject destroys the previous account's pending deliveries.
        db.sql("""
                DELETE FROM notification_device WHERE (token=? OR (app=? AND installation_id=?))
                AND (subject<>? OR app<>? OR installation_id<>?)
                """).params(d.token(), d.app(), d.installationId(), subject, d.app(), d.installationId()).update();
        int changed = db.sql("""
                INSERT INTO notification_device(id,subject,app,installation_id,token,locale) VALUES (?,?,?,?,?,?)
                ON CONFLICT(app,installation_id) DO UPDATE SET token=excluded.token,locale=excluded.locale,updated_at=now()
                WHERE notification_device.subject=excluded.subject
                """).params(UUID.randomUUID(), subject, d.app(), d.installationId(), d.token(), d.locale()).update();
        if (changed == 0) throw new ApiException(HttpStatus.CONFLICT, "device_changed", "Retry registration");
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @DeleteMapping("/devices")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    void revoke(Authentication auth, @RequestParam String app, @RequestParam UUID installationId) {
        db.sql("DELETE FROM notification_device WHERE subject=? AND app=? AND installation_id=?")
                .params(owner(auth, app, false), app, installationId).update();
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @GetMapping("/preferences")
    Preferences preferences(Authentication auth, @RequestParam String app) {
        return new Preferences(db.sql("SELECT push_enabled FROM notification_preference WHERE subject=? AND app=?")
                .params(owner(auth, app, true), app).query(Boolean.class).optional().orElse(true));
    }

    @PreAuthorize("hasAnyAuthority('ROLE_consumer', 'ROLE_business', 'ROLE_pro')")
    @PutMapping("/preferences")
    Preferences update(Authentication auth, @RequestParam String app, @RequestBody Preferences p) {
        if (p.pushEnabled() == null) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_preference", "Missing pushEnabled");
        db.sql("""
                INSERT INTO notification_preference(subject,app,push_enabled) VALUES(?,?,?)
                ON CONFLICT(subject,app) DO UPDATE SET push_enabled=excluded.push_enabled,updated_at=now()
                """).params(owner(auth, app, true), app, p.pushEnabled()).update();
        return p;
    }
}
