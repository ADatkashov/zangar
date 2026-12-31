package com.zangar.homeservices.notifications.application;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.shared.Shards;
import com.zangar.homeservices.notifications.application.DeviceModels.Device;
import com.zangar.homeservices.notifications.application.DeviceModels.Preferences;
import com.zangar.homeservices.notifications.domain.AudienceDevices;
import com.zangar.homeservices.notifications.infrastructure.DeviceRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.core.Authentication;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Devices and preferences of one application; the token must have been issued to that application. */
@Service
public class DeviceService {
    private final DeviceRepository devices;

    private final Shards shards;

    private final GlobalSync global;
    private final AudienceDevices audienceDevices;

    DeviceService(DeviceRepository devices, Shards shards, AudienceDevices audienceDevices, GlobalSync global) {
        this.global = global;
        this.audienceDevices = audienceDevices;
        this.devices = devices;
        this.shards = shards;
    }

    /** The specialist row lives on the shard of the company's city; devices are written on the primary. */
    private boolean isWorkingSpecialist(String subject) {
        return shards.several()
                ? shards.find("SELECT 1 FROM specialist WHERE subject = ? AND active AND NOT restricted", subject)
                        .isPresent()
                : devices.isWorkingSpecialist(subject);
    }

    private String owner(Authentication auth, String app, boolean requireMembership) {
        Jwt jwt = (Jwt) auth.getPrincipal();
        String subject = jwt.getSubject();
        String role = "client".equals(app) ? "consumer" : app;
        if (app == null || !app.matches("client|business|pro|control")
                || !("zangar-" + app).equals(jwt.getClaimAsString("azp"))
                || auth.getAuthorities().stream().noneMatch(a -> a.getAuthority().equals("ROLE_" + role))
                || ("control".equals(app) && !jwt.getAudience().contains("zangar-control-api"))
                || (requireMembership && "business".equals(app) && !devices.isPartnerMember(subject))
                || (requireMembership && "pro".equals(app) && !isWorkingSpecialist(subject))) {
            throw new ApiException(HttpStatus.FORBIDDEN, "invalid_app", "Application access denied");
        }
        return subject;
    }

    @Transactional
    public void register(Authentication auth, Device d) {
        String subject = owner(auth, d.app(), false);
        if (!audienceDevices.mayRegister(subject, d.app())) owner(auth, d.app(), true);
        if (d.installationId() == null || !("android".equals(d.platform()) || "ios".equals(d.platform())) || d.locale() == null
                || !d.locale().matches("ru|kk|en") || d.token() == null || !d.token().matches("[A-Za-z0-9_:.\\-]{20,2048}"))
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_device", "Invalid device");
        var registration = devices.register(subject, d);
        if (registration.changed() == 0) throw new ApiException(HttpStatus.CONFLICT, "device_changed", "Retry registration");
        registration.removed().forEach(id -> global.changed(GlobalSync.Record.DEVICE, id));
        global.changed(GlobalSync.Record.DEVICE, d.app() + ":" + d.installationId());
    }

    @Transactional
    public void revoke(Authentication auth, String app, UUID installationId) {
        devices.delete(owner(auth,app,false), app, installationId);
        global.changed(GlobalSync.Record.DEVICE, app + ":" + installationId);
    }

    public Preferences preferences(Authentication auth, String app) {
        String subject = owner(auth,app,true);
        return inForce(subject, app);
    }

    private Preferences inForce(String subject, String app) {
        return devices.restricted(subject, app,
                devices.preferences(subject, app).orElse(new Preferences(true,false,true,true,true)));
    }

    /** Partial update: only the fields that are present change; the settings in force are returned. */
    @Transactional
    public Preferences update(Authentication auth, String app, Preferences p) {
        if (p.pushEnabled() == null && p.hideDetails() == null && p.ordersEnabled() == null
                && p.remindersEnabled() == null && p.supportEnabled() == null)
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_preference", "No preference given");
        String subject = owner(auth,app,true);
        Preferences before = inForce(subject, app);
        devices.savePreferences(subject, app, p);
        chosen(subject, app, "push", p.pushEnabled(), before.pushEnabled());
        chosen(subject, app, "orders", p.ordersEnabled(), before.ordersEnabled());
        chosen(subject, app, "reminders", p.remindersEnabled(), before.remindersEnabled());
        chosen(subject, app, "support", p.supportEnabled(), before.supportEnabled());
        chosen(subject, app, "details", p.hideDetails() == null ? null : !p.hideDetails(), !before.hideDetails());
        return inForce(subject, app);
    }

    /** {@code allowed} null: the request did not mention the setting. */
    private void chosen(String subject, String app, String setting, Boolean allowed, boolean before) {
        if (allowed == null) return;
        if (allowed) devices.lift(subject, app, setting);
        if (allowed != before) global.preference(subject, app, setting, allowed);
    }
}
