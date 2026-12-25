package com.zangar.beauty.notifications.application;

import com.zangar.beauty.notifications.domain.Device;
import com.zangar.beauty.notifications.domain.Preferences;
import com.zangar.beauty.notifications.infrastructure.DeviceRepository;
import com.zangar.beauty.web.ApiException;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Beauty push devices. Separate storage and contract from Home Services; Beauty has no Control push. */
@Service
public class DeviceService {
    private final DeviceRepository devices;

    DeviceService(DeviceRepository devices) {
        this.devices = devices;
    }

    @Transactional
    public void register(Authentication auth, Device d) {
        String subject = owner(auth, d.app(), true);
        if (d.installationId() == null || !"android".equals(d.platform()) || d.locale() == null
                || !d.locale().matches("ru|kk|en") || d.token() == null || !d.token().matches("[A-Za-z0-9_:.\\-]{20,2048}"))
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_device", "Invalid device");
        devices.removeOtherBindings(subject, d);
        if (devices.upsert(subject, d) == 0) throw new ApiException(HttpStatus.CONFLICT, "device_changed", "Retry registration");
    }

    public void revoke(Authentication auth, String app, java.util.UUID installationId) {
        devices.delete(owner(auth, app, false), app, installationId);
    }

    public Preferences preferences(Authentication auth, String app) {
        return new Preferences(devices.pushEnabled(owner(auth, app, true), app).orElse(true));
    }

    public Preferences updatePreferences(Authentication auth, String app, Preferences p) {
        if (p.pushEnabled() == null) throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_preference", "Missing pushEnabled");
        devices.savePreference(owner(auth, app, true), app, p.pushEnabled());
        return p;
    }

    /** The token's client, role and (for writes) tenant membership must all match the application. */
    private String owner(Authentication auth, String app, boolean requireMembership) {
        Jwt jwt = (Jwt) auth.getPrincipal();
        String subject = jwt.getSubject();
        String role = "client".equals(app) ? "consumer" : app;
        if (app == null || !app.matches("client|business|pro")
                || !("zangar-" + app).equals(jwt.getClaimAsString("azp"))
                || auth.getAuthorities().stream().noneMatch(a -> a.getAuthority().equals("ROLE_" + role))
                || (requireMembership && "business".equals(app) && !devices.isActivePartnerMember(subject))
                || (requireMembership && "pro".equals(app) && !devices.isActiveSpecialist(subject))) {
            throw new ApiException(HttpStatus.FORBIDDEN, "invalid_app", "Application access denied");
        }
        return subject;
    }
}
