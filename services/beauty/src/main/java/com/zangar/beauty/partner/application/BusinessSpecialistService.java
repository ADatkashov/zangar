package com.zangar.beauty.partner.application;

import com.zangar.beauty.appointment.application.SpecialistCommitments;
import com.zangar.beauty.partner.domain.SpecialistView;
import com.zangar.beauty.partner.infrastructure.SpecialistAccountRepository;
import com.zangar.beauty.partner.infrastructure.SpecialistRepository;
import com.zangar.beauty.security.TenantAccess;
import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/** Business management of the salon's specialists. */
@Service
public class BusinessSpecialistService {
    /** Longer than any bookable date, so every future booking is covered. */
    private static final Duration BOOKING_HORIZON = Duration.ofDays(366);

    private final SpecialistRepository specialists;
    private final TenantAccess tenants;

    private final SpecialistAccountRepository accounts;
    private final SpecialistCommitments commitments;
    private final Clock clock;

    BusinessSpecialistService(SpecialistRepository specialists, SpecialistAccountRepository accounts,
                              SpecialistCommitments commitments, TenantAccess tenants, Clock clock) {
        this.specialists = specialists;
        this.accounts = accounts;
        this.commitments = commitments;
        this.tenants = tenants;
        this.clock = clock;
    }

    @Transactional(readOnly = true)
    public List<SpecialistView> specialists(Jwt jwt) {
        return specialists.listByPartner(tenants.partnerOf(jwt).id());
    }

    @Transactional
    public SpecialistView create(Jwt jwt, SpecialistWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        UUID id = UUID.randomUUID();
        specialists.insert(id, partner.id(), body.name().strip());
        return specialists.findByPartner(partner.id(), id).orElseThrow(BusinessSpecialistService::notFound);
    }

    @Transactional
    public void setAvailability(Jwt jwt, UUID id, AvailabilityWrite body) {
        TenantAccess.PartnerContext partner = tenants.partnerOf(jwt);
        if (specialists.setAvailability(partner.id(), id, body.available()) == 0) {
            throw notFound();
        }
    }

    /** Renames, deactivates or reactivates. A specialist with bookings cannot be deactivated. */
    @Transactional
    public SpecialistView update(Jwt jwt, UUID id, SpecialistUpdate body) {
        UUID partnerId = tenants.partnerOf(jwt).id();
        if (!tenants.ownSpecialist(partnerId, id)) throw notFound();
        boolean wasActive = specialists.findByPartner(partnerId, id).orElseThrow(BusinessSpecialistService::notFound).active();
        if (!body.active()) {
            Instant now = clock.instant();
            commitments.requireFree(partnerId, id, now, now.plus(BOOKING_HORIZON));
        }
        accounts.lock(id);
        specialists.update(partnerId, id, body.name().strip(), body.active());
        if (!body.active()) {
            accounts.revokeOpenInvites(id, clock.instant());
        }
        if (wasActive != body.active()) {
            accounts.addEvent(id, partnerId, "business", jwt.getSubject(), body.active() ? "activated" : "deactivated", null);
        }
        return specialists.findByPartner(partnerId, id).orElseThrow(BusinessSpecialistService::notFound);
    }

    static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
    }
}
