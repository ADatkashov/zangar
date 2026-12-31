package com.zangar.homeservices.onboarding.application.control;

import com.zangar.homeservices.shared.GlobalSync;
import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Application;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Decision;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Event;
import com.zangar.homeservices.onboarding.domain.ApplicationRules;
import com.zangar.homeservices.onboarding.infrastructure.BusinessApplicationRepository;
import com.zangar.homeservices.onboarding.infrastructure.BusinessApplicationRepository.ApplicationRow;
import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import static com.zangar.homeservices.onboarding.domain.ApplicationRules.conflict;
import static com.zangar.homeservices.onboarding.domain.ApplicationRules.invalid;
import static com.zangar.homeservices.onboarding.domain.ApplicationRules.requireStatus;
import com.zangar.homeservices.shared.ControlEventLog;
import org.springframework.security.oauth2.jwt.Jwt;
import java.util.Locale;

/** Control's side of onboarding: the queue, history and the moderation decision that creates a partner. */
@Service
public class ApplicationReviewService {
    private final BusinessApplicationRepository applications;
    private final PhotoStorage storage;

    private final GlobalSync global;
    private final ControlEventLog audit;

    ApplicationReviewService(BusinessApplicationRepository applications, PhotoStorage storage, GlobalSync global, ControlEventLog audit) {
        this.audit = audit;
        this.global = global;
        this.applications = applications;
        this.storage = storage;
    }

    public List<Application> queue(int page, int size) {
        return applications.queue(page, size);
    }

    public Application application(UUID id) {
        return load(id).view();
    }

    public List<Event> history(UUID id) {
        load(id);
        return applications.history(id);
    }

    @Transactional
    public Application moderate(UUID id, Jwt actor, Decision input) {
        String operator = actor.getSubject();
        ApplicationRow row = applications.byId(id, true).orElseThrow(ApplicationRules::notFound);
        if (!input.submissionId().equals(row.submissionId())) {
            throw conflict("stale_application", "Reload the application before making a decision");
        }
        if (operator.equals(row.subject())) throw new ApiException(HttpStatus.FORBIDDEN, "self_review", "Self-review is forbidden");
        switch (input.action()) {
            case "START" -> {
                requireStatus(row.status(), "SUBMITTED");
                applications.transition(row.id(), operator, "UNDER_REVIEW");
            }
            case "REJECT" -> {
                requireStatus(row.status(), "UNDER_REVIEW");
                String reason = ApplicationRules.optional(input.reason());
                if (reason == null || input.corrections() == null || input.corrections().isEmpty()
                        || input.corrections().stream().anyMatch(s -> s.contains("\n") || s.contains("\r"))) {
                    throw invalid("rejection_details_required", "Provide a reason and a list of corrections");
                }
                String corrections = String.join("\n", input.corrections());
                String stage = input.correctionStage() == null ? "profile" : input.correctionStage();
                applications.reject(id, reason, corrections, stage);
                applications.event(id, operator, "REJECTED", reason, corrections, stage, null);
            }
            case "APPROVE" -> {
                requireStatus(row.status(), "UNDER_REVIEW");
                if (!Boolean.TRUE.equals(input.authorityVerified())) {
                    throw invalid("authority_required", "Verify authority to represent the company");
                }
                activate(row, operator);
            }
            default -> throw invalid("invalid_action", "Unsupported moderation decision");
        }
        // The operator audit log shows who decided; reasons and applicant data stay in the application's own history.
        audit.record(actor, "business_application." + input.action().toLowerCase(Locale.ROOT), id);
        return load(id).view();
    }

    public PhotoStorage.UploadTarget controlLogo(UUID id) {
        return storage.viewUrl(ApplicationRules.requireLogo(load(id).logoKey()));
    }

    private void activate(ApplicationRow row, String operator) {
        UUID partner = UUID.randomUUID();
        applications.createPartner(partner, row.tradeName().strip());
        int inserted = applications.addMember(row.subject(), partner);
        if (inserted != 1) throw conflict("already_linked", "An organization is already linked");
        global.changed(GlobalSync.Record.COMPANY, partner);
        applications.event(row.id(), operator, "APPROVED", null, null, null, null);
        applications.markActive(row.id(), partner);
        applications.event(row.id(), operator, "ACTIVE", null, null, null, null);
    }

    private ApplicationRow load(UUID id) {
        return applications.byId(id, false).orElseThrow(ApplicationRules::notFound);
    }
}
