package com.zangar.homeservices.specialists.application.control;

import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.Profile;
import com.zangar.homeservices.specialists.application.ControlSpecialistProfileDtos.ProfileInput;
import com.zangar.homeservices.specialists.infrastructure.SpecialistProfileRepository;
import com.zangar.homeservices.web.ApiException;
import com.zangar.homeservices.shared.ControlEventLog;
import com.zangar.homeservices.specialists.application.SpecialistDirectory;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

@Service
public class ControlSpecialistProfileService {
    private final SpecialistProfileRepository repo;
    private final ControlEventLog audit;
    private final SpecialistDirectory directory;

    ControlSpecialistProfileService(SpecialistProfileRepository repo, ControlEventLog audit, SpecialistDirectory directory) {
        this.directory = directory;
        this.repo = repo;
        this.audit = audit;
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
    }

    @Transactional(readOnly = true)
    public Profile profile(UUID id) {
        var d = repo.profile(id).orElseThrow(ControlSpecialistProfileService::notFound);
        var docs = repo.documents(id);
        return new Profile(d.id(), d.name(), d.phone(), d.specialtyRu(), d.specialtyKk(), d.specialtyEn(), d.experienceYears(),
                d.partnerId(), d.partnerName(), d.city(), d.active(), d.verified(), d.restricted(), d.available(), d.createdAt(),
                d.lastActivityAt(), d.orders(), d.completed(), d.cancelled(), d.successPercent(), d.rating(), d.reviews(), docs);
    }

    @Transactional
    public Profile edit(Jwt actor, UUID id, ProfileInput in) {
        if (repo.update(id, in) == 0) {
            throw notFound();
        }
        audit.record(actor, "specialist.edit", id);
        return profile(id);
    }

    /** Deactivation is refused while the specialist still holds a live job; reactivation is always allowed. Idempotent. */
    @Transactional
    public Profile setActive(Jwt actor, UUID id, boolean active) {
        if (!active) directory.lock(id); // before the row lock, the order an assignment takes them in
        Boolean current = repo.lockActive(id).orElseThrow(ControlSpecialistProfileService::notFound);
        if (current != active) {
            if (!active && repo.hasLiveJobs(id)) {
                throw new ApiException(HttpStatus.CONFLICT, "has_open_jobs", "The specialist still has live jobs");
            }
            repo.setActive(id, active);
            audit.record(actor, active ? "specialist.activate" : "specialist.deactivate", id);
        }
        return profile(id);
    }
}
