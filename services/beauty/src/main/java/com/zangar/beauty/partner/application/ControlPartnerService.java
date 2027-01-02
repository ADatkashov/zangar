package com.zangar.beauty.partner.application;

import com.zangar.beauty.operators.application.ControlAuditLog;
import com.zangar.beauty.partner.domain.PartnerRegistrationPolicy;
import com.zangar.beauty.partner.domain.PartnerView;
import com.zangar.beauty.partner.infrastructure.PartnerRepository;
import com.zangar.beauty.shared.GlobalEvents;
import com.zangar.beauty.shared.SalonCities;
import com.zangar.beauty.web.ApiException;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Control-only registration of salon tenants. */
@Service
public class ControlPartnerService {
    private final PartnerRepository partners;
    private final ControlAuditLog audit;

    private final ObjectProvider<SalonCities> cities;
    private final ObjectProvider<GlobalEvents> global;

    public ControlPartnerService(PartnerRepository partners, ControlAuditLog audit,
                                 ObjectProvider<SalonCities> cities, ObjectProvider<GlobalEvents> global) {
        this.cities = cities;
        this.global = global;
        this.partners = partners;
        this.audit = audit;
    }

    @Transactional
    public PartnerView create(Jwt actor, PartnerCreate body) {
        PartnerRegistrationPolicy.requireCompleteLocation(body.latitude(), body.longitude());
        // With the city registry: an unknown or inactive city is refused, and the city gives the default time zone.
        SalonCities registry = cities.getIfAvailable();
        var cityZone = registry == null ? java.util.Optional.<String>empty() : registry.timeZoneOf(body.city());
        String requested = body.timezone();
        String timezone = PartnerRegistrationPolicy.timezoneOrDefault(
                requested == null || requested.isBlank() ? cityZone.orElse(requested) : requested);
        if (partners.memberExists(body.memberSubject())) {
            throw new ApiException(HttpStatus.CONFLICT, "partner_member_exists", "Partner member already exists");
        }
        UUID id = UUID.randomUUID();
        partners.insert(id, body.name().strip(), body.city(), body.addressText(), body.latitude(), body.longitude(), timezone);
        partners.addMember(body.memberSubject(), id);
        audit.record(actor, "partner.created", "partner", id, null, Map.of("city", body.city()), null);
        global.ifAvailable(events -> events.partnerChanged(id));
        return view(id);
    }

    private PartnerView view(UUID id) {
        return partners.find(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "partner_not_found", "Partner not found"));
    }
}
