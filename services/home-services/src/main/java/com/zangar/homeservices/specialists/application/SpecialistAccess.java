package com.zangar.homeservices.specialists.application;

import com.zangar.homeservices.specialists.application.SpecialistDtos.SpecialistView;
import com.zangar.homeservices.specialists.infrastructure.SpecialistRepository;
import com.zangar.homeservices.web.ApiException;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Component;

/** Resolves the calling specialist from the token subject; never from request input. */
@Component
public class SpecialistAccess {
    private final SpecialistRepository specialists;

    SpecialistAccess(SpecialistRepository specialists) {
        this.specialists = specialists;
    }

    private static ApiException notASpecialist() {
        return new ApiException(HttpStatus.FORBIDDEN, "not_a_specialist", "No specialist account is linked");
    }

    /** The caller's usable specialist account: linked, active and not restricted. */
    public SpecialistView require(String subject) {
        SpecialistView linked = specialists.specialistViewOfSubject(subject).orElseThrow(SpecialistAccess::notASpecialist);
        if (!linked.active()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "specialist_deactivated", "The specialist account was deactivated by the company");
        }
        if (linked.restricted()) {
            throw new ApiException(HttpStatus.FORBIDDEN, "account_restricted", "The specialist account is temporarily restricted");
        }
        return linked;
    }

    public UUID specialist(String subject) {
        return require(subject).id();
    }

    /** The active specialist linked to the subject, restricted or not; 403 {@code not_a_specialist} otherwise. */
    public UUID linkedSpecialist(String subject) {
        return specialists.specialistOfSubject(subject).orElseThrow(SpecialistAccess::notASpecialist);
    }

    public Optional<SpecialistView> linked(String subject) {
        return specialists.specialistViewOfSubject(subject);
    }
}
