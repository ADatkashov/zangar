package com.zangar.homeservices.onboarding.application;

import com.zangar.homeservices.media.domain.PhotoStorage;
import com.zangar.homeservices.onboarding.domain.RegistrationNumber;
import com.zangar.homeservices.web.ApiException;
import java.net.URI;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import static com.zangar.homeservices.onboarding.application.OnboardingModels.*;

@Service
public class OnboardingService {
    private static final org.slf4j.Logger LOG = org.slf4j.LoggerFactory.getLogger(OnboardingService.class);
    private static final Option HOME_SERVICES = new Option("home-services", "Домашние услуги", "Үй қызметтері", "Home services");
    private static final String APPLICATIONS = "SELECT * FROM business_application";
    private final JdbcClient jdbc;
    private final PhotoStorage storage;
    private final Policy policy;

    public OnboardingService(JdbcClient jdbc, PhotoStorage storage,
            @Value("${zangar.security.issuer}") String issuer,
            @Value("${zangar.business.policy.version:}") String policyVersion,
            @Value("${zangar.business.policy.terms-url:}") String termsUrl,
            @Value("${zangar.business.policy.privacy-url:}") String privacyUrl) {
        this.jdbc = jdbc;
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
        var cities = jdbc.sql("SELECT slug, name_ru, name_kk, name_en FROM city WHERE active ORDER BY slug")
                .query(Option.class).list();
        return new Setup(List.of(HOME_SERVICES), cities, policy);
    }

    public Application current(String subject, boolean legacyBusiness) {
        var row = jdbc.sql(APPLICATIONS + " WHERE subject = :subject")
                .param("subject", subject).query(Row.class).optional();
        UUID partner = legacyBusiness ? partnerOf(subject) : null;
        if (partner != null && row.filter(it -> "ACTIVE".equals(it.status())).isEmpty()) {
            return empty("ACTIVE", partner);
        }
        return row.map(Row::view).orElseGet(() -> empty("DRAFT", null));
    }

    @Transactional
    public Application saveRepresentative(String subject, Representative body) {
        requirePolicy(body.policyVersion());
        jdbc.sql("INSERT INTO business_application(id, subject) VALUES (:id, :subject) ON CONFLICT (subject) DO NOTHING")
                .param("id", UUID.randomUUID()).param("subject", subject).update();
        Row row = editable(subject);
        jdbc.sql("""
                UPDATE business_application SET first_name = :firstName, last_name = :lastName,
                    patronymic = :patronymic, email = :email, position = :position,
                    accepted_at = CASE WHEN accepted_policy IS DISTINCT FROM :version THEN clock_timestamp() ELSE accepted_at END,
                    accepted_policy = :version,
                    correction_stage = NULLIF(correction_stage, 'representative') WHERE id = :id
                """)
                .param("firstName", body.firstName().strip()).param("lastName", body.lastName().strip())
                .param("patronymic", optional(body.patronymic())).param("email", optional(body.email()))
                .param("position", optional(body.position())).param("version", body.policyVersion()).param("id", row.id()).update();
        return byId(row.id(), false).view();
    }

    @Transactional
    public Application saveCompany(String subject, Company body) {
        Row row = editable(subject);
        validateCompany(body);
        jdbc.sql("""
                UPDATE business_application SET legal_form = :legalForm, registration_number = :registrationNumber,
                    official_name = :officialName, sector = :sector,
                    correction_stage = NULLIF(correction_stage, 'company') WHERE id = :id
                """).param("legalForm", body.legalForm()).param("registrationNumber", body.registrationNumber())
                .param("officialName", body.officialName().strip()).param("sector", body.sector())
                .param("id", row.id()).update();
        return byId(row.id(), false).view();
    }

    @Transactional
    public Application saveProfile(String subject, Profile body) {
        Row row = editable(subject);
        if (row.company() == null) throw conflict("company_required", "Company details are required");
        requireCity(body.city());
        jdbc.sql("""
                UPDATE business_application SET trade_name = :tradeName, description = :description,
                    city = :city, address = :address, phone = :phone, whatsapp = :whatsapp,
                    correction_stage = NULLIF(correction_stage, 'profile') WHERE id = :id
                """).param("tradeName", body.tradeName().strip()).param("description", body.description().strip())
                .param("city", body.city()).param("address", body.address().strip()).param("phone", body.phone())
                .param("whatsapp", body.whatsapp()).param("id", row.id()).update();
        return byId(row.id(), false).view();
    }

    @Transactional
    public Application edit(String subject) {
        return editable(subject).view();
    }

    @Transactional
    public Application submit(String subject, UUID key) {
        Row row = lockOwner(subject);
        boolean replay = jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM business_application_event
                    WHERE application_id = :id AND idempotency_key = :key)
                """).param("id", row.id()).param("key", key).query(Boolean.class).single();
        if (replay) return row.view();
        requireStatus(row, "DRAFT");
        if (partnerOf(subject) != null) throw conflict("already_linked", "An organization is already linked");
        if (row.representative() == null || row.company() == null || row.profile() == null) {
            throw conflict("draft_incomplete", "Complete all required sections");
        }
        requirePolicy(row.acceptedPolicy());
        validateCompany(row.company());
        requireCity(row.city());
        try {
            jdbc.sql("""
                    UPDATE business_application SET status = 'SUBMITTED', submitted_at = clock_timestamp(), submission_id = :submission,
                        rejection_reason = NULL, corrections = NULL, correction_stage = NULL WHERE id = :id
                    """).param("id", row.id()).param("submission", UUID.randomUUID()).update();
        } catch (DuplicateKeyException e) {
            throw conflict("registration_in_use", "This identifier already has a pending or active application");
        }
        event(row.id(), subject, "SUBMITTED", null, null, null, key);
        return byId(row.id(), false).view();
    }

    public List<Application> queue(int page, int size) {
        return jdbc.sql(APPLICATIONS + """
                 WHERE status <> 'DRAFT'
                 ORDER BY (status IN ('SUBMITTED', 'UNDER_REVIEW')) DESC, submitted_at DESC, id
                 LIMIT :size OFFSET :offset
                """)
                .param("size", size).param("offset", (long) page * size)
                .query(Row.class).list().stream().map(Row::view).toList();
    }

    public Application application(UUID id) {
        return byId(id, false).view();
    }

    public List<Event> history(UUID id) {
        byId(id, false);
        return jdbc.sql("""
                SELECT status, occurred_at, actor_subject, reason, corrections, correction_stage
                FROM business_application_event WHERE application_id = :id ORDER BY occurred_at, id
                """).param("id", id).query(Event.class).list();
    }

    @Transactional
    public Application moderate(UUID id, String operator, Decision input) {
        Row row = byId(id, true);
        if (!input.submissionId().equals(row.submissionId())) {
            throw conflict("stale_application", "Reload the application before making a decision");
        }
        if (operator.equals(row.subject())) throw new ApiException(HttpStatus.FORBIDDEN, "self_review", "Self-review is forbidden");
        switch (input.action()) {
            case "START" -> {
                requireStatus(row, "SUBMITTED");
                transition(row, operator, "UNDER_REVIEW");
            }
            case "REJECT" -> {
                requireStatus(row, "UNDER_REVIEW");
                String reason = optional(input.reason());
                if (reason == null || input.corrections() == null || input.corrections().isEmpty()
                        || input.corrections().stream().anyMatch(s -> s.contains("\n") || s.contains("\r"))) {
                    throw invalid("rejection_details_required", "Provide a reason and a list of corrections");
                }
                String corrections = String.join("\n", input.corrections());
                String stage = input.correctionStage() == null ? "profile" : input.correctionStage();
                jdbc.sql("""
                        UPDATE business_application SET status = 'REJECTED', rejection_reason = :reason,
                            corrections = :corrections, correction_stage = :stage WHERE id = :id
                        """).param("reason", reason).param("corrections", corrections).param("stage", stage).param("id", id).update();
                event(id, operator, "REJECTED", reason, corrections, stage, null);
            }
            case "APPROVE" -> {
                requireStatus(row, "UNDER_REVIEW");
                if (!Boolean.TRUE.equals(input.authorityVerified())) {
                    throw invalid("authority_required", "Verify authority to represent the company");
                }
                activate(row, operator);
            }
            default -> throw invalid("invalid_action", "Unsupported moderation decision");
        }
        return byId(id, false).view();
    }

    @Transactional
    public Application putLogo(String subject, byte[] bytes) {
        String type = LogoImage.contentType(bytes);
        Row row = editable(subject);
        String key = "business-logos/" + row.id() + "/" + UUID.randomUUID();
        cleanupLogoAfterCompletion(row.logoKey(), key);
        storage.putImage(key, type, bytes);
        jdbc.sql("UPDATE business_application SET logo_key = :key WHERE id = :id")
                .param("key", key).param("id", row.id()).update();
        return byId(row.id(), false).view();
    }

    @Transactional
    public Application removeLogo(String subject) {
        Row row = editable(subject);
        cleanupLogoAfterCompletion(row.logoKey(), null);
        jdbc.sql("UPDATE business_application SET logo_key = NULL WHERE id = :id").param("id", row.id()).update();
        return byId(row.id(), false).view();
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
        var key = jdbc.sql("SELECT logo_key FROM business_application WHERE subject = :subject")
                .param("subject", subject).query(String.class).optional();
        return viewLogo(key.orElse(null));
    }

    public PhotoStorage.UploadTarget controlLogo(UUID id) {
        return viewLogo(byId(id, false).logoKey());
    }

    private PhotoStorage.UploadTarget viewLogo(String key) {
        if (key == null) throw notFound();
        return storage.viewUrl(key);
    }

    private void activate(Row row, String operator) {
        UUID partner = UUID.randomUUID();
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :name)")
                .param("id", partner).param("name", row.tradeName().strip()).update();
        int inserted = jdbc.sql("""
                INSERT INTO partner_member(subject, partner_id) VALUES (:subject, :partner)
                ON CONFLICT (subject) DO NOTHING
                """).param("subject", row.subject()).param("partner", partner).update();
        if (inserted != 1) throw conflict("already_linked", "An organization is already linked");
        event(row.id(), operator, "APPROVED", null, null, null, null);
        jdbc.sql("UPDATE business_application SET status = 'ACTIVE', partner_id = :partner WHERE id = :id")
                .param("partner", partner).param("id", row.id()).update();
        event(row.id(), operator, "ACTIVE", null, null, null, null);
    }

    private void transition(Row row, String actor, String status) {
        jdbc.sql("UPDATE business_application SET status = :status WHERE id = :id")
                .param("status", status).param("id", row.id()).update();
        event(row.id(), actor, status, null, null, null, null);
    }

    private void event(UUID id, String actor, String status, String reason, String corrections, String stage, UUID key) {
        jdbc.sql("""
                INSERT INTO business_application_event(id, application_id, actor_subject, status, reason, corrections, correction_stage, idempotency_key)
                VALUES (:event, :id, :actor, :status, :reason, :corrections, :stage, :key)
                """).param("event", UUID.randomUUID()).param("id", id).param("actor", actor).param("status", status)
                .param("reason", reason).param("corrections", corrections).param("stage", stage).param("key", key).update();
    }

    private UUID partnerOf(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :subject")
                .param("subject", subject).query(UUID.class).optional().orElse(null);
    }

    private Row editable(String subject) {
        Row row = lockOwner(subject);
        if ("REJECTED".equals(row.status())) {
            transition(row, subject, "DRAFT");
            return byId(row.id(), false);
        }
        requireStatus(row, "DRAFT");
        return row;
    }

    private Row lockOwner(String subject) {
        return jdbc.sql(APPLICATIONS + " WHERE subject = :subject FOR UPDATE")
                .param("subject", subject).query(Row.class).optional().orElseThrow(OnboardingService::notFound);
    }

    private Row byId(UUID id, boolean lock) {
        return jdbc.sql(APPLICATIONS + " WHERE id = :id" + (lock ? " FOR UPDATE" : ""))
                .param("id", id).query(Row.class).optional().orElseThrow(OnboardingService::notFound);
    }

    private void requirePolicy(String version) {
        if (policy == null || !policy.version().equals(version)) {
            throw conflict("policy_required", "Accept the current legal documents");
        }
    }

    private static void validateCompany(Company body) {
        if (!RegistrationNumber.valid(body.registrationNumber())) {
            throw invalid("invalid_registration_number", "Check the company identifier");
        }
        if (!HOME_SERVICES.slug().equals(body.sector())) throw invalid("invalid_sector", "This sector is unavailable");
    }

    private void requireCity(String city) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :city AND active)")
                .param("city", city).query(Boolean.class).single()) {
            throw invalid("invalid_city", "This city is unavailable");
        }
    }

    private static void requireStatus(Row row, String allowed) {
        if (!allowed.equals(row.status())) throw conflict("invalid_transition", "This action is unavailable for the current status");
    }

    private static boolean https(String value) {
        try {
            URI uri = URI.create(value);
            return "https".equals(uri.getScheme()) && uri.getHost() != null && uri.getUserInfo() == null;
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    private static String optional(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }

    private static Application empty(String status, UUID partner) {
        return new Application(null, status, null, null, null, false, null, null, null, List.of(), null, partner);
    }

    private static ApiException notFound() {
        return new ApiException(HttpStatus.NOT_FOUND, "application_not_found", "Application not found");
    }

    private static ApiException invalid(String code, String message) {
        return new ApiException(HttpStatus.BAD_REQUEST, code, message);
    }

    private static ApiException conflict(String code, String message) {
        return new ApiException(HttpStatus.CONFLICT, code, message);
    }

    record Row(UUID id, String subject, String status, String firstName, String lastName, String patronymic,
            String email, String position, String acceptedPolicy, String legalForm, String registrationNumber,
            String officialName, String sector, String tradeName, String description, String city, String address,
            String phone, String whatsapp, String logoKey, OffsetDateTime submittedAt, UUID submissionId, String rejectionReason,
            String corrections, String correctionStage, UUID partnerId) {
        Representative representative() {
            return firstName == null ? null : new Representative(firstName, lastName, patronymic, email, position, acceptedPolicy);
        }

        Company company() {
            return legalForm == null ? null : new Company(legalForm, registrationNumber, officialName, sector);
        }

        Profile profile() {
            return tradeName == null ? null : new Profile(tradeName, description, city, address, phone, whatsapp);
        }

        Application view() {
            return new Application(id, status, representative(), company(), profile(), logoKey != null,
                    submittedAt, submissionId, rejectionReason, corrections == null ? List.of() : corrections.lines().toList(), correctionStage, partnerId);
        }
    }
}
