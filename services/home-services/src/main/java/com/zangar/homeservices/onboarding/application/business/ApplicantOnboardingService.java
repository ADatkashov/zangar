package com.zangar.homeservices.onboarding.application.business;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.onboarding.application.OnboardingModels.*;
import com.zangar.homeservices.onboarding.domain.ApplicationRules;
import com.zangar.homeservices.onboarding.domain.LogoImage;
import com.zangar.homeservices.onboarding.infrastructure.BusinessApplicationRepository;
import com.zangar.homeservices.onboarding.infrastructure.BusinessApplicationRepository.ApplicationRow;
import java.net.URI;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import static com.zangar.homeservices.onboarding.domain.ApplicationRules.conflict;
import static com.zangar.homeservices.onboarding.domain.ApplicationRules.invalid;
import static com.zangar.homeservices.onboarding.domain.ApplicationRules.requireStatus;

/** The applicant's side of onboarding: the draft, its sections and logo, and submission. */
@Service
public class ApplicantOnboardingService {
    private static final org.slf4j.Logger LOG = org.slf4j.LoggerFactory.getLogger(ApplicantOnboardingService.class);
    private static final Option HOME_SERVICES = new Option("home-services", "Домашние услуги", "Үй қызметтері", "Home services");
    private final BusinessApplicationRepository applications;
    private final PhotoStorage storage;
    private final Policy policy;

    public ApplicantOnboardingService(BusinessApplicationRepository applications, PhotoStorage storage,
            @Value("${zangar.security.issuer}") String issuer,
            @Value("${zangar.business.policy.version:}") String policyVersion,
            @Value("${zangar.business.policy.terms-url:}") String termsUrl,
            @Value("${zangar.business.policy.privacy-url:}") String privacyUrl) {
        this.applications = applications;
        this.storage = storage;
        if (!policyVersion.isBlank() && https(termsUrl) && https(privacyUrl)) {
            policy = new Policy(policyVersion, termsUrl, privacyUrl, false);
        } else if (issuer.endsWith("/realms/zangar-dev")) {
            policy = new Policy("dev-fixture-1", null, null, true);
        } else {
            policy = null;
        }
    }

    public Setup setup() {
        var cities = applications.activeCities();
        return new Setup(List.of(HOME_SERVICES), cities, policy);
    }

    public Application current(String subject, boolean legacyBusiness) {
        var row = applications.bySubject(subject);
        UUID partner = legacyBusiness ? applications.partnerOf(subject) : null;
        if (partner != null && row.filter(it -> "ACTIVE".equals(it.status())).isEmpty()) {
            return empty("ACTIVE", partner);
        }
        return row.map(ApplicationRow::view).orElseGet(() -> empty("DRAFT", null));
    }

    @Transactional
    public Application saveRepresentative(String subject, Representative body) {
        requirePolicy(body.policyVersion());
        applications.createIfAbsent(subject);
        ApplicationRow row = editable(subject);
        applications.updateRepresentative(row.id(), body);
        return load(row.id()).view();
    }

    @Transactional
    public Application saveCompany(String subject, Company body) {
        ApplicationRow row = editable(subject);
        validateCompany(body);
        applications.updateCompany(row.id(), body);
        return load(row.id()).view();
    }

    @Transactional
    public Application saveProfile(String subject, Profile body) {
        ApplicationRow row = editable(subject);
        if (row.company() == null) throw conflict("company_required", "Company details are required");
        requireCity(body.city());
        applications.updateProfile(row.id(), body);
        return load(row.id()).view();
    }

    @Transactional
    public Application edit(String subject) {
        return editable(subject).view();
    }

    @Transactional
    public Application submit(String subject, UUID key) {
        ApplicationRow row = lockOwner(subject);
        boolean replay = applications.submittedWith(row.id(), key);
        if (replay) return row.view();
        requireStatus(row.status(), "DRAFT");
        if (applications.partnerOf(subject) != null) throw conflict("already_linked", "An organization is already linked");
        if (row.representative() == null || row.company() == null || row.profile() == null) {
            throw conflict("draft_incomplete", "Complete all required sections");
        }
        requirePolicy(row.acceptedPolicy());
        validateCompany(row.company());
        requireCity(row.city());
        try {
            applications.markSubmitted(row.id());
        } catch (DuplicateKeyException e) {
            throw conflict("registration_in_use", "This identifier already has a pending or active application");
        }
        applications.event(row.id(), subject, "SUBMITTED", null, null, null, key);
        return load(row.id()).view();
    }

    @Transactional
    public Application putLogo(String subject, byte[] bytes) {
        String type = LogoImage.contentType(bytes);
        ApplicationRow row = editable(subject);
        String key = "business-logos/" + row.id() + "/" + UUID.randomUUID();
        cleanupLogoAfterCompletion(row.logoKey(), key);
        storage.putImage(key, type, LogoImage.withoutMetadata(bytes));
        applications.setLogo(row.id(), key);
        return load(row.id()).view();
    }

    @Transactional
    public Application removeLogo(String subject) {
        ApplicationRow row = editable(subject);
        cleanupLogoAfterCompletion(row.logoKey(), null);
        applications.clearLogo(row.id());
        return load(row.id()).view();
    }

    private void cleanupLogoAfterCompletion(String previous, String uploaded) {
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
            @Override
            public void afterCompletion(int status) {
                String discard = switch (status) {
                    case STATUS_COMMITTED -> previous;
                    case STATUS_ROLLED_BACK -> uploaded;
                    default -> null;
                };
                if (discard == null) return;
                try {
                    storage.deleteImage(discard);
                } catch (RuntimeException e) {
                    // The object remains private; no raw storage identifiers or signed URLs are logged.
                    LOG.warn("Business logo cleanup could not complete");
                }
            }
        });
    }

    public PhotoStorage.UploadTarget logo(String subject) {
        var key = applications.logoKeyOf(subject);
        return storage.viewUrl(ApplicationRules.requireLogo(key.orElse(null)));
    }

    private void requirePolicy(String version) {
        if (policy == null || !policy.version().equals(version)) {
            throw conflict("policy_required", "Accept the current legal documents");
        }
    }

    private ApplicationRow editable(String subject) {
        ApplicationRow row = lockOwner(subject);
        if ("REJECTED".equals(row.status())) {
            applications.transition(row.id(), subject, "DRAFT");
            return load(row.id());
        }
        requireStatus(row.status(), "DRAFT");
        return row;
    }

    private ApplicationRow lockOwner(String subject) {
        return applications.lockBySubject(subject).orElseThrow(ApplicationRules::notFound);
    }

    private ApplicationRow load(UUID id) {
        return applications.byId(id, false).orElseThrow(ApplicationRules::notFound);
    }

    private static void validateCompany(Company body) {
        ApplicationRules.requireCompany(body.registrationNumber(), body.sector(), HOME_SERVICES.slug());
    }

    private void requireCity(String city) {
        if (!applications.activeCity(city)) {
            throw invalid("invalid_city", "This city is unavailable");
        }
    }

    private static boolean https(String value) {
        try {
            URI uri = URI.create(value);
            return "https".equals(uri.getScheme()) && uri.getHost() != null && uri.getUserInfo() == null;
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    private static Application empty(String status, UUID partner) {
        return new Application(null, status, null, null, null, false, null, null, null, List.of(), null, partner);
    }
}
