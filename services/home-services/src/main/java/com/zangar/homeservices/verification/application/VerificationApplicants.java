package com.zangar.homeservices.verification.application;

import com.zangar.homeservices.partners.application.PartnerAccess;
import com.zangar.homeservices.partners.domain.Permission;
import com.zangar.homeservices.specialists.application.SpecialistAccess;
import com.zangar.homeservices.verification.application.VerificationModels.Subject;
import com.zangar.homeservices.verification.application.VerificationSubmissionService.Applicant;
import com.zangar.homeservices.verification.domain.VerificationRules;
import com.zangar.homeservices.verification.infrastructure.VerificationRepository;
import java.util.UUID;
import org.springframework.stereotype.Component;

/** Turns a token subject into the company or specialist it may act for. */
@Component
public class VerificationApplicants {
    private final PartnerAccess partners;
    private final SpecialistAccess specialists;
    private final VerificationRepository requests;

    VerificationApplicants(PartnerAccess partners, SpecialistAccess specialists, VerificationRepository requests) {
        this.partners = partners;
        this.specialists = specialists;
        this.requests = requests;
    }

    public Applicant companyReader(String subject) {
        return company(subject, Permission.PROFILE_READ);
    }

    public Applicant companyOwner(String subject) {
        return company(subject, Permission.PROFILE_WRITE);
    }

    public Applicant specialist(String subject) {
        var specialist = specialists.require(subject);
        UUID partner = requests.partnerOfSpecialist(specialist.id()).orElseThrow(VerificationRules::notFound);
        return new Applicant(subject, "pro", new Subject("specialist", specialist.id(), specialist.name(), partner));
    }

    private Applicant company(String subject, Permission permission) {
        UUID partner = partners.require(subject, permission);
        String name = requests.partnerName(partner).orElseThrow(VerificationRules::notFound);
        return new Applicant(subject, "business", new Subject("company", partner, name, partner));
    }
}
