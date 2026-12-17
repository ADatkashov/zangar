package com.zangar.beauty.appointment;

import com.zangar.beauty.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Objects;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import java.util.regex.Pattern;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionTemplate;

/**
 * Beauty appointment lifecycle. The server owns every transition; clients call fixed
 * action endpoints and never send a target status or price.
 */
@Service
public class AppointmentService {
    private static final Pattern IDEMPOTENCY_KEY = Pattern.compile("[A-Za-z0-9_-]{8,64}");
    private static final Set<String> STATUSES = Set.of(
            "pending", "confirmed", "declined", "assigned", "accepted", "in_progress", "completed", "cancelled", "no_show");

    private final JdbcClient jdbc;
    private final SlotsService slots;
    private final Clock clock;
    private final TransactionTemplate tx;

    public AppointmentService(JdbcClient jdbc, SlotsService slots, Clock clock, PlatformTransactionManager txManager) {
        this.jdbc = jdbc;
        this.slots = slots;
        this.clock = clock;
        this.tx = new TransactionTemplate(txManager);
    }

    public record CreateAppointment(UUID serviceId, UUID specialistId, OffsetDateTime slotStart) {}
    public record TimeOffView(UUID id, UUID specialistId, OffsetDateTime startsAt, OffsetDateTime endsAt, String reason) {}

    private record Scope(String where, Map<String, Object> params) {}

    private static Scope consumerScope(String consumer, UUID id) {
        Map<String, Object> params = new HashMap<>();
        params.put("id", id);
        params.put("consumer", consumer);
        return new Scope("a.id = :id AND a.consumer_subject = :consumer", params);
    }

    private static Scope partnerScope(UUID partnerId, UUID id) {
        Map<String, Object> params = new HashMap<>();
        params.put("id", id);
        params.put("partner", partnerId);
        return new Scope("a.id = :id AND a.partner_id = :partner", params);
    }

    private static Scope proScope(UUID specialistId, UUID id) {
        Map<String, Object> params = new HashMap<>();
        params.put("id", id);
        params.put("specialist", specialistId);
        return new Scope("a.id = :id AND a.specialist_id = :specialist", params);
    }

    private Optional<AppointmentViews.AppointmentView> findScoped(Scope scope, String language, boolean includeReason) {
        var statement = jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + "WHERE " + scope.where());
        for (var e : scope.params().entrySet()) statement = statement.param(e.getKey(), e.getValue());
        return statement.query((rs, i) -> AppointmentViews.map(rs, language, includeReason)).optional();
    }

    private AppointmentViews.AppointmentView requiredScoped(Scope scope, String language, boolean includeReason) {
        return findScoped(scope, language, includeReason)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }

    private Optional<AppointmentViews.AppointmentView> byIdempotency(String consumer, String key) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM
                        + "WHERE a.consumer_subject = :consumer AND a.idempotency_key = :key")
                .param("consumer", consumer)
                .param("key", key)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", true))
                .optional();
    }

    private static String blankToNull(String value) {
        return value == null || value.isBlank() ? null : value.strip();
    }

    private void addEvent(UUID appointmentId, String actorRole, String actorSubject, String action, String from, String to, String detail) {
        jdbc.sql("""
                        INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, from_status, to_status, detail)
                        VALUES (:id, :role, :subject, :action, :from, :to, :detail)
                        """)
                .param("id", appointmentId)
                .param("role", actorRole)
                .param("subject", actorSubject)
                .param("action", action)
                .param("from", from)
                .param("to", to)
                .param("detail", detail)
                .update();
    }

    // ---- Consumer -------------------------------------------------------------

    public AppointmentViews.AppointmentView create(String consumer, String key, CreateAppointment request) {
        if (key == null || !IDEMPOTENCY_KEY.matcher(key).matches()) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "idempotency_key_required", "A valid Idempotency-Key header is required");
        }
        try {
            return tx.execute(status -> createIn(consumer, key, request));
        } catch (DataIntegrityViolationException e) {
            Optional<AppointmentViews.AppointmentView> existing = byIdempotency(consumer, key);
            if (existing.isPresent()) return replayOf(existing.get(), request);
            throw new ApiException(HttpStatus.CONFLICT, "slot_taken", "The slot is no longer available");
        }
    }

    private AppointmentViews.AppointmentView createIn(String consumer, String key, CreateAppointment request) {
        Optional<AppointmentViews.AppointmentView> existing = byIdempotency(consumer, key);
        if (existing.isPresent()) return replayOf(existing.get(), request);

        SlotsService.ServiceContext service = slots.loadBookableService(request.serviceId());
        slots.validateSlot(service, request.specialistId(), request.slotStart(), null);
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO appointment_request (
                            id, service_id, partner_id, specialist_id, consumer_subject,
                            service_title_ru, service_title_kk, service_title_en, partner_name, city,
                            price_type, price_from_tenge, currency, duration_minutes, buffer_minutes,
                            slot_start, slot_end, status, idempotency_key)
                        VALUES (:id, :service, :partner, :specialist, :consumer,
                            :titleRu, :titleKk, :titleEn, :partnerName, :city,
                            :priceType, :price, :currency, :duration, :buffer,
                            :slot, :slotEnd, 'pending', :key)
                        """)
                .param("id", id)
                .param("service", service.id())
                .param("partner", service.partnerId())
                .param("specialist", request.specialistId())
                .param("consumer", consumer)
                .param("titleRu", service.titleRu())
                .param("titleKk", blankToNull(service.titleKk()))
                .param("titleEn", blankToNull(service.titleEn()))
                .param("partnerName", service.partnerName())
                .param("city", service.city())
                .param("priceType", service.priceType())
                .param("price", service.priceFromTenge())
                .param("currency", service.currency())
                .param("duration", service.durationMinutes())
                .param("buffer", service.bufferMinutes())
                .param("slot", request.slotStart().withOffsetSameInstant(ZoneOffset.UTC))
                .param("slotEnd", request.slotStart().plusMinutes(service.occupiedMinutes()).withOffsetSameInstant(ZoneOffset.UTC))
                .param("key", key)
                .update();
        addEvent(id, "consumer", consumer, "create", null, "pending", null);
        return requiredScoped(consumerScope(consumer, id), "ru", true);
    }

    private AppointmentViews.AppointmentView replayOf(AppointmentViews.AppointmentView existing, CreateAppointment request) {
        boolean same = existing.serviceId().equals(request.serviceId())
                && Objects.equals(existing.specialistId(), request.specialistId())
                && existing.slotStart().toInstant().equals(request.slotStart().toInstant());
        if (!same) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "idempotency_key_reused", "The Idempotency-Key was used for a different request");
        }
        return existing;
    }

    @Transactional(readOnly = true)
    public List<AppointmentViews.AppointmentView> consumerAppointments(String consumer, String language, String status) {
        String checkedStatus = checkedStatus(status);
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE a.consumer_subject = :consumer
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT 200
                        """)
                .param("consumer", consumer)
                .param("status", checkedStatus)
                .query((rs, i) -> AppointmentViews.map(rs, language, true))
                .list();
    }

    @Transactional(readOnly = true)
    public AppointmentViews.AppointmentView consumerAppointment(String consumer, UUID id, String language) {
        return requiredScoped(consumerScope(consumer, id), language, true);
    }

    @Transactional
    public AppointmentViews.AppointmentView cancelConsumer(String consumer, UUID id, String reason) {
        Scope scope = consumerScope(consumer, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", true);
        return transition(scope, current, Set.of("pending", "confirmed", "assigned", "accepted"), "cancelled",
                "cancel", "consumer", consumer, blankToNull(reason), null, false, blankToNull(reason), true, "ru", true);
    }

    @Transactional
    public AppointmentViews.AppointmentView rescheduleConsumer(String consumer, UUID id, OffsetDateTime newSlot) {
        Scope scope = consumerScope(consumer, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", true);
        return reschedule(scope, current, "consumer", consumer, newSlot.toInstant(), current.specialistId(), "ru", true);
    }

    // ---- Business -------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<AppointmentViews.AppointmentView> partnerAppointments(UUID partnerId, String status) {
        String checkedStatus = checkedStatus(status);
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE a.partner_id = :partner
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start, a.id LIMIT 200
                        """)
                .param("partner", partnerId)
                .param("status", checkedStatus)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .list();
    }

    @Transactional(readOnly = true)
    public AppointmentViews.AppointmentView partnerAppointment(UUID partnerId, UUID id) {
        return requiredScoped(partnerScope(partnerId, id), "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView confirmPartner(UUID partnerId, String subject, UUID id, UUID specialistId) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        if (!"pending".equals(current.status())) throw invalidState();
        UUID finalSpecialist = specialistId != null ? specialistId : current.specialistId();
        String to = "confirmed";
        if (finalSpecialist != null) {
            slots.assertSpecialistCanTake(partnerId, finalSpecialist, current.slotStart().toInstant(),
                    current.durationMinutes() + current.bufferMinutes(), current.id());
            to = "assigned";
        }
        return transition(scope, current, Set.of("pending"), to, "confirm", "business", subject, null,
                finalSpecialist, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView declinePartner(UUID partnerId, String subject, UUID id) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("pending"), "declined", "decline", "business", subject, null,
                null, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView assignPartner(UUID partnerId, String subject, UUID id, UUID specialistId) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        if (!"confirmed".equals(current.status())) throw invalidState();
        slots.assertSpecialistCanTake(partnerId, specialistId, current.slotStart().toInstant(),
                current.durationMinutes() + current.bufferMinutes(), current.id());
        return transition(scope, current, Set.of("confirmed"), "assigned", "assign", "business", subject, null,
                specialistId, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView cancelPartner(UUID partnerId, String subject, UUID id) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("confirmed", "assigned", "accepted"), "cancelled", "cancel", "business", subject, null,
                null, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView startPartner(UUID partnerId, String subject, UUID id) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("assigned", "accepted"), "in_progress", "start", "business", subject, null,
                null, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView completePartner(UUID partnerId, String subject, UUID id) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("in_progress"), "completed", "complete", "business", subject, null,
                null, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView noShowPartner(UUID partnerId, String subject, UUID id) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        if (!Set.of("confirmed", "assigned", "accepted").contains(current.status())
                || clock.instant().isBefore(current.slotStart().toInstant())) {
            throw invalidState();
        }
        return transition(scope, current, Set.of("confirmed", "assigned", "accepted"), "no_show", "no_show", "business", subject, null,
                null, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView reschedulePartner(UUID partnerId, String subject, UUID id, OffsetDateTime newSlot, UUID specialistId) {
        Scope scope = partnerScope(partnerId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        UUID finalSpecialist = specialistId != null ? specialistId : current.specialistId();
        return reschedule(scope, current, "business", subject, newSlot.toInstant(), finalSpecialist, "ru", false);
    }

    // ---- Pro ------------------------------------------------------------------

    @Transactional(readOnly = true)
    public List<AppointmentViews.AppointmentView> proAppointments(UUID specialistId) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE a.specialist_id = :specialist
                          AND a.status IN ('assigned','accepted','in_progress','completed','no_show')
                        ORDER BY a.slot_start, a.id LIMIT 200
                        """)
                .param("specialist", specialistId)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .list();
    }

    @Transactional(readOnly = true)
    public AppointmentViews.AppointmentView proAppointment(UUID specialistId, UUID id) {
        return requiredScoped(proScope(specialistId, id), "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView acceptPro(UUID specialistId, String subject, UUID id) {
        Scope scope = proScope(specialistId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("assigned"), "accepted", "accept", "pro", subject, null,
                null, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView declinePro(UUID specialistId, String subject, UUID id) {
        Scope scope = proScope(specialistId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("assigned", "accepted"), "confirmed", "decline", "pro", subject, null,
                null, true, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView startPro(UUID specialistId, String subject, UUID id) {
        Scope scope = proScope(specialistId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("accepted"), "in_progress", "start", "pro", subject, null,
                null, false, null, false, "ru", false);
    }

    @Transactional
    public AppointmentViews.AppointmentView completePro(UUID specialistId, String subject, UUID id) {
        Scope scope = proScope(specialistId, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", false);
        return transition(scope, current, Set.of("in_progress"), "completed", "complete", "pro", subject, null,
                null, false, null, false, "ru", false);
    }

    // ---- Completion confirmation and reviews -----------------------------------

    public record ReviewInput(Integer rating, Boolean punctual, Boolean quality, Boolean tidy, String comment) {}

    @Transactional
    public AppointmentViews.AppointmentView confirmCompletion(String consumer, UUID id) {
        Scope scope = consumerScope(consumer, id);
        AppointmentViews.AppointmentView current = requiredScoped(scope, "ru", true);
        if (!"completed".equals(current.status())) throw invalidState();
        jdbc.sql("""
                        INSERT INTO completion_confirmation (appointment_id, consumer_subject)
                        VALUES (:id, :consumer)
                        ON CONFLICT (appointment_id) DO NOTHING
                        """)
                .param("id", id).param("consumer", consumer).update();
        return requiredScoped(scope, "ru", true);
    }

    @Transactional
    public ReviewViews.ReviewView createReview(String consumer, UUID id, ReviewInput input) {
        AppointmentViews.AppointmentView current = requiredScoped(consumerScope(consumer, id), "ru", true);
        if (!"completed".equals(current.status())) throw invalidState();
        UUID reviewId = UUID.randomUUID();
        int inserted = jdbc.sql("""
                        INSERT INTO review (id, appointment_id, consumer_subject, rating, punctual, quality, tidy, comment)
                        VALUES (:id, :appointment, :consumer, :rating, :punctual, :quality, :tidy, :comment)
                        ON CONFLICT (appointment_id) DO NOTHING
                        """)
                .param("id", reviewId)
                .param("appointment", id)
                .param("consumer", consumer)
                .param("rating", input.rating())
                .param("punctual", input.punctual())
                .param("quality", input.quality())
                .param("tidy", input.tidy())
                .param("comment", blankToNull(input.comment()))
                .update();
        if (inserted == 0) {
            throw new ApiException(HttpStatus.CONFLICT, "review_exists", "A review already exists for this appointment");
        }
        return consumerReview(consumer, id);
    }

    @Transactional(readOnly = true)
    public ReviewViews.ReviewView consumerReview(String consumer, UUID appointmentId) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM
                        + "WHERE a.id = :appointment AND r.consumer_subject = :consumer")
                .param("appointment", appointmentId)
                .param("consumer", consumer)
                .query((rs, i) -> ReviewViews.map(rs))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }

    @Transactional(readOnly = true)
    public ReviewViews.ReviewView partnerReview(UUID partnerId, UUID appointmentId) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM
                        + "WHERE a.id = :appointment AND a.partner_id = :partner")
                .param("appointment", appointmentId)
                .param("partner", partnerId)
                .query((rs, i) -> ReviewViews.map(rs))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }

    @Transactional(readOnly = true)
    public List<ReviewViews.ReviewView> partnerReviews(UUID partnerId, Boolean published) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + """
                        WHERE a.partner_id = :partner
                          AND (CAST(:published AS boolean) IS NULL OR r.published = :published)
                        ORDER BY r.created_at DESC, r.id LIMIT 200
                        """)
                .param("partner", partnerId)
                .param("published", published)
                .query((rs, i) -> ReviewViews.map(rs))
                .list();
    }

    @Transactional(readOnly = true)
    public List<ReviewViews.ReviewView> proReviews(UUID specialistId) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + """
                        WHERE a.specialist_id = :specialist
                        ORDER BY r.created_at DESC, r.id LIMIT 200
                        """)
                .param("specialist", specialistId)
                .query((rs, i) -> ReviewViews.map(rs))
                .list();
    }

    @Transactional(readOnly = true)
    public List<ReviewViews.ReviewView> controlReviews(Boolean published) {
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + """
                        WHERE CAST(:published AS boolean) IS NULL OR r.published = :published
                        ORDER BY r.created_at DESC, r.id LIMIT 200
                        """)
                .param("published", published)
                .query((rs, i) -> ReviewViews.map(rs))
                .list();
    }

    @Transactional
    public ReviewViews.ReviewView setReviewPublished(UUID reviewId, boolean published) {
        int updated = jdbc.sql("""
                        UPDATE review
                        SET published = :published,
                            published_at = CASE
                                WHEN :published AND NOT published THEN current_timestamp
                                WHEN NOT :published THEN NULL
                                ELSE published_at
                            END
                        WHERE id = :id
                        """)
                .param("published", published)
                .param("id", reviewId)
                .update();
        if (updated == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found");
        }
        return jdbc.sql("SELECT " + ReviewViews.COLUMNS + " " + ReviewViews.FROM + "WHERE r.id = :id")
                .param("id", reviewId)
                .query((rs, i) -> ReviewViews.map(rs))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "review_not_found", "Review not found"));
    }

    @Transactional(readOnly = true)
    public List<AppointmentViews.AppointmentView> controlAppointments(UUID partnerId, String status) {
        String checkedStatus = checkedStatus(status);
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE (CAST(:partner AS uuid) IS NULL OR a.partner_id = :partner)
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT 200
                        """)
                .param("partner", partnerId)
                .param("status", checkedStatus)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .list();
    }

    @Transactional(readOnly = true)
    public AppointmentViews.AppointmentView controlAppointment(UUID id) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + "WHERE a.id = :id")
                .param("id", id)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }

    // ---- Specialist time-off ---------------------------------------------------

    @Transactional
    public TimeOffView createTimeOff(UUID partnerId, UUID specialistId, OffsetDateTime startsAt, OffsetDateTime endsAt, String reason) {
        if (!endsAt.toInstant().isAfter(startsAt.toInstant())) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "invalid_time_off", "End must be after start");
        }
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :id AND partner_id = :partner)")
                .param("id", specialistId).param("partner", partnerId).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        UUID id = UUID.randomUUID();
        jdbc.sql("""
                        INSERT INTO specialist_time_off (id, specialist_id, partner_id, starts_at, ends_at, reason)
                        VALUES (:id, :specialist, :partner, :starts, :ends, :reason)
                        """)
                .param("id", id)
                .param("specialist", specialistId)
                .param("partner", partnerId)
                .param("starts", startsAt.withOffsetSameInstant(ZoneOffset.UTC))
                .param("ends", endsAt.withOffsetSameInstant(ZoneOffset.UTC))
                .param("reason", blankToNull(reason))
                .update();
        return timeOffById(partnerId, specialistId, id);
    }

    @Transactional(readOnly = true)
    public List<TimeOffView> timeOffs(UUID partnerId, UUID specialistId) {
        if (!jdbc.sql("SELECT EXISTS (SELECT 1 FROM specialist WHERE id = :id AND partner_id = :partner)")
                .param("id", specialistId).param("partner", partnerId).query(Boolean.class).single()) {
            throw new ApiException(HttpStatus.NOT_FOUND, "specialist_not_found", "Specialist not found");
        }
        return jdbc.sql("""
                        SELECT id, specialist_id, starts_at, ends_at, reason FROM specialist_time_off
                        WHERE specialist_id = :specialist AND partner_id = :partner
                        ORDER BY starts_at, id
                        """)
                .param("specialist", specialistId)
                .param("partner", partnerId)
                .query((rs, i) -> new TimeOffView(
                        rs.getObject("id", UUID.class), rs.getObject("specialist_id", UUID.class),
                        rs.getObject("starts_at", OffsetDateTime.class), rs.getObject("ends_at", OffsetDateTime.class), rs.getString("reason")))
                .list();
    }

    @Transactional
    public void deleteTimeOff(UUID partnerId, UUID specialistId, UUID timeOffId) {
        int deleted = jdbc.sql("DELETE FROM specialist_time_off WHERE id = :id AND specialist_id = :specialist AND partner_id = :partner")
                .param("id", timeOffId).param("specialist", specialistId).param("partner", partnerId).update();
        if (deleted == 0) {
            throw new ApiException(HttpStatus.NOT_FOUND, "time_off_not_found", "Time off not found");
        }
    }

    private TimeOffView timeOffById(UUID partnerId, UUID specialistId, UUID id) {
        return jdbc.sql("SELECT id, specialist_id, starts_at, ends_at, reason FROM specialist_time_off WHERE id = :id AND specialist_id = :specialist AND partner_id = :partner")
                .param("id", id).param("specialist", specialistId).param("partner", partnerId)
                .query((rs, i) -> new TimeOffView(
                        rs.getObject("id", UUID.class), rs.getObject("specialist_id", UUID.class),
                        rs.getObject("starts_at", OffsetDateTime.class), rs.getObject("ends_at", OffsetDateTime.class), rs.getString("reason")))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "time_off_not_found", "Time off not found"));
    }

    // ---- Shared transition machinery ------------------------------------------

    private AppointmentViews.AppointmentView reschedule(
            Scope scope, AppointmentViews.AppointmentView current, String actorRole, String actorSubject,
            java.time.Instant newSlot, UUID finalSpecialist, String language, boolean includeReason) {
        if (!Set.of("pending", "confirmed", "assigned", "accepted").contains(current.status())) throw invalidState();
        SlotsService.ServiceContext service = slots.loadBookableService(current.serviceId());
        OffsetDateTime requested = newSlot.atOffset(ZoneOffset.UTC);
        slots.validateSlot(service, finalSpecialist, requested, current.id());
        String to = "accepted".equals(current.status()) ? "assigned" : current.status();
        Map<String, Object> params = new HashMap<>(scope.params());
        params.put("slot", requested);
        params.put("slotEnd", requested.plusMinutes(current.durationMinutes() + current.bufferMinutes()));
        params.put("specialist", finalSpecialist);
        params.put("from0", current.status());
        params.put("to", to);
        var statement = jdbc.sql("""
                        UPDATE appointment_request AS a
                        SET slot_start = :slot, slot_end = :slotEnd, specialist_id = CAST(:specialist AS uuid),
                            status = :to, version = version + 1, updated_at = current_timestamp
                        WHERE %s AND status IN (:from0)
                        """.formatted(scope.where()));
        for (var e : params.entrySet()) statement = statement.param(e.getKey(), e.getValue());
        if (statement.update() == 0) throw invalidState();
        addEvent(current.id(), actorRole, actorSubject, "reschedule", current.status(), to, requested.toString());
        return requiredScoped(scope, language, includeReason);
    }

    private AppointmentViews.AppointmentView transition(
            Scope scope, AppointmentViews.AppointmentView current, Collection<String> from, String to,
            String action, String actorRole, String actorSubject, String detail,
            UUID specialistId, boolean clearSpecialist, String consumerReason, boolean setConsumerReason,
            String language, boolean includeReason) {
        if (!from.contains(current.status())) throw invalidState();
        Map<String, Object> params = new HashMap<>(scope.params());
        params.put("to", to);
        params.put("specialistId", specialistId);
        params.put("clearSpecialist", clearSpecialist);
        params.put("consumerReason", consumerReason);
        params.put("setConsumerReason", setConsumerReason);
        params.put("actorRole", actorRole);
        StringBuilder placeholders = new StringBuilder();
        int index = 0;
        for (String status : from) {
            if (index++ > 0) placeholders.append(',');
            placeholders.append(":from").append(index - 1);
            params.put("from" + (index - 1), status);
        }
        var statement = jdbc.sql("""
                        UPDATE appointment_request AS a
                        SET status = :to, version = version + 1, updated_at = current_timestamp,
                            specialist_id = CASE WHEN :clearSpecialist THEN NULL ELSE COALESCE(CAST(:specialistId AS uuid), specialist_id) END,
                            consumer_cancel_reason = CASE WHEN :setConsumerReason THEN CAST(:consumerReason AS text) ELSE consumer_cancel_reason END,
                            cancelled_by_role = CASE WHEN :to IN ('cancelled','declined','no_show') THEN :actorRole ELSE cancelled_by_role END
                        WHERE %s AND status IN (%s)
                        """.formatted(scope.where(), placeholders));
        for (var e : params.entrySet()) statement = statement.param(e.getKey(), e.getValue());
        if (statement.update() == 0) throw invalidState();
        addEvent(current.id(), actorRole, actorSubject, action, current.status(), to, detail);
        return requiredScoped(scope, language, includeReason);
    }

    private String checkedStatus(String status) {
        if (status == null || status.isBlank()) return null;
        if (!STATUSES.contains(status)) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid appointment status");
        }
        return status;
    }

    private static ApiException invalidState() {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", "Appointment cannot perform this action in its current status");
    }
}
