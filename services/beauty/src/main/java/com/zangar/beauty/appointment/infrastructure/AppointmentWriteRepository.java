package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.clientcontact.domain.ClientContact;
import java.time.Instant;
import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.appointment.domain.Visit;
import com.zangar.beauty.web.Inputs;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Appointment writes. Every update repeats the audience predicate and the expected statuses. */
@Repository
public class AppointmentWriteRepository {
    private final JdbcClient jdbc;

    private final AppointmentMetrics metrics;

    AppointmentWriteRepository(JdbcClient jdbc, AppointmentMetrics metrics) {
        this.jdbc = jdbc;
        this.metrics = metrics;
    }

    public void insertPending(UUID id, String consumer, String key, CreateAppointment request, Visit visit,
                              ClientContact contact) {
        insert(id, consumer, key, request, visit, contact, "pending", "app");
    }

    /** Entered by the salon: confirmed at once, assigned when the master is already chosen. */
    public void insertFromSalon(UUID id, String consumer, String key, CreateAppointment request, Visit visit,
                                ClientContact contact) {
        insert(id, consumer, key, request, visit, contact, request.specialistId() == null ? "confirmed" : "assigned",
                "salon");
    }

    private void insert(UUID id, String consumer, String key, CreateAppointment request, Visit visit,
                        ClientContact contact, String status, String source) {
        ServiceContext primary = visit.primary();
        jdbc.sql("""
                        INSERT INTO appointment_request (
                            id, service_id, partner_id, specialist_id, consumer_subject,
                            service_title_ru, service_title_kk, service_title_en, partner_name, city,
                            price_type, price_from_tenge, currency, duration_minutes, buffer_minutes,
                            slot_start, slot_end, status, idempotency_key, request_fingerprint,
                            client_name, client_phone_masked, client_contact_source, source)
                        VALUES (:id, :service, :partner, :specialist, :consumer,
                            :titleRu, :titleKk, :titleEn, :partnerName, :city,
                            :priceType, :price, :currency, :duration, :buffer,
                            :slot, :slotEnd, :status, :key, :fingerprint,
                            :clientName, :clientPhone, :contactSource, :source)
                        """)
                .param("id", id)
                .param("service", primary.id())
                .param("partner", primary.partnerId())
                .param("specialist", request.specialistId())
                .param("consumer", consumer)
                .param("titleRu", visit.title(ServiceContext::titleRu))
                .param("titleKk", visit.title(ServiceContext::titleKk))
                .param("titleEn", visit.title(ServiceContext::titleEn))
                .param("partnerName", primary.partnerName())
                .param("city", primary.city())
                .param("priceType", visit.priceType())
                .param("price", visit.priceFromTenge())
                .param("currency", primary.currency())
                .param("duration", visit.durationMinutes())
                .param("buffer", visit.bufferMinutes())
                .param("slot", request.slotStart().withOffsetSameInstant(ZoneOffset.UTC))
                .param("slotEnd", request.slotStart().plusMinutes(visit.occupiedMinutes()).withOffsetSameInstant(ZoneOffset.UTC))
                .param("key", key)
                .param("status", status)
                .param("source", source)
                .param("clientName", contact.name())
                .param("clientPhone", contact.phoneMasked())
                .param("contactSource", contact.source())
                .param("fingerprint", request.fingerprint())
                .update();
        insertItems(id, visit);
    }

    private void insertItems(UUID appointmentId, Visit visit) {
        int position = 0;
        for (ServiceContext item : visit.services()) {
            jdbc.sql("""
                            INSERT INTO appointment_item (appointment_id, position, service_id, partner_id,
                                title_ru, title_kk, title_en, price_type, price_from_tenge, duration_minutes, buffer_minutes)
                            VALUES (:appointment, :position, :service, :partner,
                                :titleRu, :titleKk, :titleEn, :priceType, :price, :duration, :buffer)
                            """)
                    .param("appointment", appointmentId)
                    .param("position", position++)
                    .param("service", item.id())
                    .param("partner", item.partnerId())
                    .param("titleRu", item.titleRu())
                    .param("titleKk", Inputs.blankToNull(item.titleKk()))
                    .param("titleEn", Inputs.blankToNull(item.titleEn()))
                    .param("priceType", item.priceType())
                    .param("price", item.priceFromTenge())
                    .param("duration", item.durationMinutes())
                    .param("buffer", item.bufferMinutes())
                    .update();
        }
    }

    /** Returns the number of rows changed: zero when the scope or expected status no longer matches. */
    public int reschedule(AppointmentScope scope, OffsetDateTime requested, OffsetDateTime slotEnd,
                          UUID finalSpecialist, int version, String from, String to) {
        Map<String, Object> params = new HashMap<>(scope.params());
        params.put("slot", requested);
        params.put("slotEnd", slotEnd);
        params.put("specialist", finalSpecialist);
        params.put("from0", from);
        params.put("version", version);
        params.put("to", to);
        var statement = jdbc.sql("""
                        UPDATE appointment_request AS a
                        SET slot_start = :slot, slot_end = :slotEnd, specialist_id = CAST(:specialist AS uuid),
                            status = :to, version = version + 1, updated_at = current_timestamp
                        WHERE %s AND status IN (:from0) AND version = :version
                        """.formatted(scope.where()));
        for (var e : params.entrySet()) statement = statement.param(e.getKey(), e.getValue());
        return statement.update();
    }

    /** Locks the visit, if the scope can see it, until the transaction ends. */
    public void lock(AppointmentScope scope) {
        var statement = jdbc.sql("SELECT 1 FROM appointment_request AS a WHERE %s FOR NO KEY UPDATE".formatted(scope.where()));
        for (var e : scope.params().entrySet()) statement = statement.param(e.getKey(), e.getValue());
        statement.query((rs, i) -> 0).list();
    }

    /** Returns the number of rows changed: zero when the scope or expected status no longer matches. */
    public int changeStatus(AppointmentScope scope, Collection<String> from, String to, UUID specialistId,
                            boolean clearSpecialist, String consumerReason, boolean setConsumerReason, String actorRole,
                            Integer expectedVersion) {
        Map<String, Object> params = new HashMap<>(scope.params());
        params.put("to", to);
        params.put("specialistId", specialistId);
        params.put("clearSpecialist", clearSpecialist);
        params.put("consumerReason", consumerReason);
        params.put("setConsumerReason", setConsumerReason);
        params.put("actorRole", actorRole);
        params.put("expected", expectedVersion);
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
                          AND (CAST(:expected AS integer) IS NULL OR version = CAST(:expected AS integer))
                        """.formatted(scope.where(), placeholders));
        for (var e : params.entrySet()) statement = statement.param(e.getKey(), e.getValue());
        return statement.update();
    }

    public void confirmCompletion(UUID id, String consumer) {
        jdbc.sql("""
                        INSERT INTO completion_confirmation (appointment_id, consumer_subject)
                        VALUES (:id, :consumer)
                        ON CONFLICT (appointment_id) DO NOTHING
                        """)
                .param("id", id).param("consumer", consumer).update();
    }

    public void addEvent(UUID appointmentId, String actorRole, String actorSubject, String action, String from, String to, String detail) {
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
        metrics.afterCommit(action, actorRole, 1);
    }

    /**
     * Cancels, as the system, unanswered requests whose time has come or, with a TTL, that have waited too long
     * since they were made or last moved. One statement: the status guard makes it safe on several instances.
     * Returns the expired appointments.
     */
    public List<UUID> expirePending(Instant now, Instant unansweredSince, int limit) {
        List<UUID> expired = jdbc.sql("""
                        WITH due AS (
                            SELECT id FROM appointment_request
                            WHERE status = 'pending' AND city_open(city_id)
                              AND (slot_start <= :now OR (CAST(:since AS timestamptz) IS NOT NULL AND updated_at <= :since))
                            ORDER BY slot_start LIMIT :limit FOR UPDATE SKIP LOCKED
                        ), expired AS (
                            UPDATE appointment_request a
                            SET status = 'cancelled', cancelled_by_role = 'system', version = a.version + 1,
                                updated_at = current_timestamp
                            FROM due WHERE a.id = due.id AND a.status = 'pending'
                            RETURNING a.id
                        )
                        INSERT INTO appointment_event (appointment_id, actor_role, actor_subject, action, from_status, to_status)
                        SELECT id, 'system', 'system', 'cancel', 'pending', 'cancelled' FROM expired
                        RETURNING appointment_id
                        """)
                .param("now", now.atOffset(ZoneOffset.UTC))
                .param("since", unansweredSince == null ? null : unansweredSince.atOffset(ZoneOffset.UTC))
                .param("limit", limit)
                .query(UUID.class)
                .list();
        metrics.afterCommit("expire", "system", expired.size());
        return expired;
    }
}
