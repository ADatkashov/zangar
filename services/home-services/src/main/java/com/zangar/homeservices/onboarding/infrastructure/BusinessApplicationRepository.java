package com.zangar.homeservices.onboarding.infrastructure;

import com.zangar.homeservices.onboarding.application.OnboardingModels.Application;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Company;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Event;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Option;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Profile;
import com.zangar.homeservices.onboarding.application.OnboardingModels.Representative;
import com.zangar.homeservices.onboarding.domain.ApplicationRules;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Business applications, their history and the partner an approval creates. */
@Repository
public class BusinessApplicationRepository {
    private static final String APPLICATIONS = "SELECT * FROM business_application";
    private final JdbcClient jdbc;

    BusinessApplicationRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public record ApplicationRow(UUID id, String subject, String status, String firstName, String lastName, String patronymic,
            String email, String position, String acceptedPolicy, String legalForm, String registrationNumber,
            String officialName, String sector, String tradeName, String description, String city, String address,
            String phone, String whatsapp, String logoKey, OffsetDateTime submittedAt, UUID submissionId, String rejectionReason,
            String corrections, String correctionStage, UUID partnerId) {
        public Representative representative() {
            return firstName == null ? null : new Representative(firstName, lastName, patronymic, email, position, acceptedPolicy);
        }

        public Company company() {
            return legalForm == null ? null : new Company(legalForm, registrationNumber, officialName, sector);
        }

        public Profile profile() {
            return tradeName == null ? null : new Profile(tradeName, description, city, address, phone, whatsapp);
        }

        public Application view() {
            return new Application(id, status, representative(), company(), profile(), logoKey != null,
                    submittedAt, submissionId, rejectionReason, corrections == null ? List.of() : corrections.lines().toList(), correctionStage, partnerId);
        }
    }

    public List<Option> activeCities() {
        return jdbc.sql("SELECT slug, name_ru, name_kk, name_en FROM city WHERE active ORDER BY slug")
                .query(Option.class).list();
    }

    public Optional<ApplicationRow> bySubject(String subject) {
        return jdbc.sql(APPLICATIONS + " WHERE subject = :subject")
                .param("subject", subject).query(ApplicationRow.class).optional();
    }

    public Optional<ApplicationRow> lockBySubject(String subject) {
        return jdbc.sql(APPLICATIONS + " WHERE subject = :subject FOR UPDATE")
                .param("subject", subject).query(ApplicationRow.class).optional();
    }

    public Optional<ApplicationRow> byId(UUID id, boolean lock) {
        return jdbc.sql(APPLICATIONS + " WHERE id = :id" + (lock ? " FOR UPDATE" : ""))
                .param("id", id).query(ApplicationRow.class).optional();
    }

    public void createIfAbsent(String subject) {
        jdbc.sql("INSERT INTO business_application(id, subject) VALUES (:id, :subject) ON CONFLICT (subject) DO NOTHING")
                .param("id", UUID.randomUUID()).param("subject", subject).update();
    }

    public void updateRepresentative(UUID id, Representative body) {
        jdbc.sql("""
                UPDATE business_application SET first_name = :firstName, last_name = :lastName,
                    patronymic = :patronymic, email = :email, position = :position,
                    accepted_at = CASE WHEN accepted_policy IS DISTINCT FROM :version THEN clock_timestamp() ELSE accepted_at END,
                    accepted_policy = :version,
                    correction_stage = NULLIF(correction_stage, 'representative') WHERE id = :id
                """)
                .param("firstName", body.firstName().strip()).param("lastName", body.lastName().strip())
                .param("patronymic", ApplicationRules.optional(body.patronymic())).param("email", ApplicationRules.optional(body.email()))
                .param("position", ApplicationRules.optional(body.position())).param("version", body.policyVersion()).param("id", id).update();
    }

    public void updateCompany(UUID id, Company body) {
        jdbc.sql("""
                UPDATE business_application SET legal_form = :legalForm, registration_number = :registrationNumber,
                    official_name = :officialName, sector = :sector,
                    correction_stage = NULLIF(correction_stage, 'company') WHERE id = :id
                """).param("legalForm", body.legalForm()).param("registrationNumber", body.registrationNumber())
                .param("officialName", body.officialName().strip()).param("sector", body.sector())
                .param("id", id).update();
    }

    public void updateProfile(UUID id, Profile body) {
        jdbc.sql("""
                UPDATE business_application SET trade_name = :tradeName, description = :description,
                    city = :city, address = :address, phone = :phone, whatsapp = :whatsapp,
                    correction_stage = NULLIF(correction_stage, 'profile') WHERE id = :id
                """).param("tradeName", body.tradeName().strip()).param("description", body.description().strip())
                .param("city", body.city()).param("address", body.address().strip()).param("phone", body.phone())
                .param("whatsapp", body.whatsapp()).param("id", id).update();
    }

    /** Whether this idempotency key already submitted the application. */
    public boolean submittedWith(UUID id, UUID key) {
        return jdbc.sql("""
                SELECT EXISTS (SELECT 1 FROM business_application_event
                    WHERE application_id = :id AND idempotency_key = :key)
                """).param("id", id).param("key", key).query(Boolean.class).single();
    }

    /** Throws {@code DuplicateKeyException} when the registration number is taken. */
    public void markSubmitted(UUID id) {
        jdbc.sql("""
                UPDATE business_application SET status = 'SUBMITTED', submitted_at = clock_timestamp(), submission_id = :submission,
                    rejection_reason = NULL, corrections = NULL, correction_stage = NULL WHERE id = :id
                """).param("id", id).param("submission", UUID.randomUUID()).update();
    }

    public List<Application> queue(int page, int size) {
        return jdbc.sql(APPLICATIONS + """
                 WHERE status <> 'DRAFT'
                 ORDER BY (status IN ('SUBMITTED', 'UNDER_REVIEW')) DESC, submitted_at DESC, id
                 LIMIT :size OFFSET :offset
                """)
                .param("size", size).param("offset", (long) page * size)
                .query(ApplicationRow.class).list().stream().map(ApplicationRow::view).toList();
    }

    public List<Event> history(UUID id) {
        return jdbc.sql("""
                SELECT status, occurred_at, actor_subject, reason, corrections, correction_stage
                FROM business_application_event WHERE application_id = :id ORDER BY occurred_at, id
                """).param("id", id).query(Event.class).list();
    }

    public void reject(UUID id, String reason, String corrections, String stage) {
        jdbc.sql("""
                UPDATE business_application SET status = 'REJECTED', rejection_reason = :reason,
                    corrections = :corrections, correction_stage = :stage WHERE id = :id
                """).param("reason", reason).param("corrections", corrections).param("stage", stage).param("id", id).update();
    }

    public void setLogo(UUID id, String key) {
        jdbc.sql("UPDATE business_application SET logo_key = :key WHERE id = :id")
                .param("key", key).param("id", id).update();
    }

    public void clearLogo(UUID id) {
        jdbc.sql("UPDATE business_application SET logo_key = NULL WHERE id = :id").param("id", id).update();
    }

    public Optional<String> logoKeyOf(String subject) {
        return jdbc.sql("SELECT logo_key FROM business_application WHERE subject = :subject")
                .param("subject", subject).query(String.class).optional();
    }

    public void createPartner(UUID partner, String name) {
        jdbc.sql("INSERT INTO partner(id, name) VALUES (:id, :name)")
                .param("id", partner).param("name", name).update();
    }

    /** Returns 0 when the subject already belongs to a partner. */
    public int addMember(String subject, UUID partner) {
        return jdbc.sql("""
                INSERT INTO partner_member(subject, partner_id) VALUES (:subject, :partner)
                ON CONFLICT (subject) DO NOTHING
                """).param("subject", subject).param("partner", partner).update();
    }

    /** {@code partner_id} has no foreign key (ADR-024): the link is made only to a partner that exists. */
    public void markActive(UUID id, UUID partner) {
        int linked = jdbc.sql("UPDATE business_application SET status = 'ACTIVE', partner_id = :partner WHERE id = :id "
                        + "AND EXISTS (SELECT 1 FROM partner WHERE id = :partner)")
                .param("partner", partner).param("id", id).update();
        if (linked != 1) throw new IllegalStateException("Cannot activate: the application or its partner is missing");
    }

    /** Changes the status and records it in the history. */
    public void transition(UUID id, String actor, String status) {
        jdbc.sql("UPDATE business_application SET status = :status WHERE id = :id")
                .param("status", status).param("id", id).update();
        event(id, actor, status, null, null, null, null);
    }

    public void event(UUID id, String actor, String status, String reason, String corrections, String stage, UUID key) {
        jdbc.sql("""
                INSERT INTO business_application_event(id, application_id, actor_subject, status, reason, corrections, correction_stage, idempotency_key)
                VALUES (:event, :id, :actor, :status, :reason, :corrections, :stage, :key)
                """).param("event", UUID.randomUUID()).param("id", id).param("actor", actor).param("status", status)
                .param("reason", reason).param("corrections", corrections).param("stage", stage).param("key", key).update();
    }

    /** Null when the subject belongs to no partner. */
    public UUID partnerOf(String subject) {
        return jdbc.sql("SELECT partner_id FROM partner_member WHERE subject = :subject")
                .param("subject", subject).query(UUID.class).optional().orElse(null);
    }

    public boolean activeCity(String city) {
        return jdbc.sql("SELECT EXISTS (SELECT 1 FROM city WHERE slug = :city AND active)")
                .param("city", city).query(Boolean.class).single();
    }
}
