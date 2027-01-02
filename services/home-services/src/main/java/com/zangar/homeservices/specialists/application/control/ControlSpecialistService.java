package com.zangar.homeservices.specialists.application.control;

import com.zangar.homeservices.restrictions.application.RestrictionDtos;
import com.zangar.homeservices.restrictions.application.RestrictionLedger;
import com.zangar.homeservices.restrictions.application.SubjectType;
import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequest;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.ConnectionRequestPage;
import com.zangar.homeservices.specialists.application.ControlSpecialistDtos.SpecialistService;
import com.zangar.homeservices.specialists.infrastructure.ControlSpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.web.ControlPage;
import com.zangar.homeservices.web.ControlQuery;
import java.util.Set;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Specialist connection requests: approving verifies the specialist, rejecting restricts the account (both reversible through the
 * existing verification and restriction endpoints). Decisions are final here: a decided request is never reopened.
 */
@Service
public class ControlSpecialistService {
    private final ControlSpecialistRepository repo;
    private final ControlEventLog audit;

    private final SecurityEvents events;

    private final RestrictionLedger ledger;

    ControlSpecialistService(ControlSpecialistRepository repo, ControlEventLog audit, SecurityEvents events,
                             RestrictionLedger ledger) {
        this.ledger = ledger;
        this.events = events;
        this.repo = repo;
        this.audit = audit;
    }

    @Transactional(readOnly = true)
    public ConnectionRequestPage requests(String status, String q, UUID partnerId, String city, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        if (status != null && !status.isEmpty() && !Set.of("new", "in_review", "approved", "rejected").contains(status)) {
            throw ControlQuery.invalid("Unknown status");
        }
        status = status == null || status.isEmpty() ? null : status;
        city = city == null || city.isEmpty() ? null : city;
        if (city != null && !city.matches("[a-z][a-z-]{1,39}")) {
            throw ControlQuery.invalid("Unknown city");
        }
        var page = repo.requests(status, ControlQuery.text(q), partnerId, city, limit, offset);
        return new ConnectionRequestPage(page.total(), page.counts(), page.items());
    }

    @Transactional
    public ConnectionRequest decide(Jwt actor, UUID id, String decision, String reason) {
        var current = repo.lockRequest(id)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "request_not_found", "Connection request not found"));
        String note = ControlQuery.blankToNull(reason);
        if ("rejected".equals(decision) && note == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "reason_required", "A rejection needs a reason");
        }
        if (!current.getKey().equals(decision)) {
            if ("approved".equals(current.getKey()) || "rejected".equals(current.getKey())) {
                throw new ApiException(HttpStatus.CONFLICT, "request_decided", "The request is already decided");
            }
            apply(actor, id, current.getValue(), decision, note);
        }
        return repo.request(id);
    }

    private void apply(Jwt actor, UUID id, UUID specialist, String decision, String note) {
        repo.decide(id, decision, note, !"in_review".equals(decision), actor.getSubject());
        if ("rejected".equals(decision)) ledger.lock(SubjectType.SPECIALIST, specialist.toString());
        if ("approved".equals(decision)) {
            // A request is decided once, so a restriction in force here is an operator's: approval does not lift it.
            repo.verify(specialist);
            report(SecurityEvents.Type.SPECIALIST_VERIFIED, specialist);
        } else if ("rejected".equals(decision)) {
            if (repo.restrict(specialist)) {
                ledger.open(SubjectType.SPECIALIST, specialist.toString(), new RestrictionDtos.Terms(note, null, null),
                        actor.getSubject(), RestrictionLedger.CONNECTION_REQUEST);
            }
            report(SecurityEvents.Type.SPECIALIST_RESTRICTED, specialist);
        }
        audit.record(actor, "specialist_request." + decision, id);
    }

    private void report(SecurityEvents.Type type, UUID specialist) {
        events.record(SecurityEvents.Event.of(type, "specialist_request.decide", "specialist", specialist).inCityOf(specialist));
    }

    @Transactional(readOnly = true)
    public ControlPage<SpecialistService> services(String q, UUID specialistId, UUID categoryId, String status, String sort,
                                            boolean descending, int limit, int offset) {
        ControlQuery.page(limit, offset, 100);
        String key = sort == null || sort.isBlank() ? "title" : sort;
        if (!ControlSpecialistRepository.sortable(key)) {
            throw ControlQuery.invalid("Unknown sort");
        }
        String text = ControlQuery.text(q);
        String st = switch (status == null ? "" : status) {
            case "" -> null;
            case "active", "inactive" -> status;
            default -> throw ControlQuery.invalid("Unknown status");
        };
        return repo.services(text, specialistId, categoryId, st, key, descending, limit, offset);
    }

    /** Idempotent link/unlink. Unlinking keeps the row (history); both sides must belong to the same partner. */
    @Transactional
    public void setLink(Jwt actor, UUID specialistId, UUID offerId, boolean active) {
        UUID specialistPartner = repo.partnerOfSpecialist(specialistId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found"));
        UUID offerPartner = repo.partnerOfOffer(offerId)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "service_not_found", "Service not found"));
        if (!specialistPartner.equals(offerPartner)) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "partner_mismatch", "The specialist and the service belong to different partners");
        }
        repo.setLink(offerId, specialistId, active);
        audit.record(actor, active ? "specialist_service.link" : "specialist_service.unlink", specialistId + "/" + offerId);
    }
}
