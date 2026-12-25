package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.CreateAppointment;
import com.zangar.beauty.appointment.domain.ServiceContext;
import com.zangar.beauty.web.Inputs;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.Collection;
import java.util.HashMap;
import java.util.Map;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Appointment writes. Every update repeats the audience predicate and the expected statuses. */
@Repository
public class AppointmentWriteRepository {
    private final JdbcClient jdbc;

    AppointmentWriteRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public void insertPending(UUID id, String consumer, String key, CreateAppointment request, ServiceContext service) {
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
                .param("titleKk", Inputs.blankToNull(service.titleKk()))
                .param("titleEn", Inputs.blankToNull(service.titleEn()))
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
    }

    /** Returns the number of rows changed: zero when the scope or expected status no longer matches. */
    public int reschedule(AppointmentScope scope, OffsetDateTime requested, OffsetDateTime slotEnd,
                          UUID finalSpecialist, String from, String to) {
        Map<String, Object> params = new HashMap<>(scope.params());
        params.put("slot", requested);
        params.put("slotEnd", slotEnd);
        params.put("specialist", finalSpecialist);
        params.put("from0", from);
        params.put("to", to);
        var statement = jdbc.sql("""
                        UPDATE appointment_request AS a
                        SET slot_start = :slot, slot_end = :slotEnd, specialist_id = CAST(:specialist AS uuid),
                            status = :to, version = version + 1, updated_at = current_timestamp
                        WHERE %s AND status IN (:from0)
                        """.formatted(scope.where()));
        for (var e : params.entrySet()) statement = statement.param(e.getKey(), e.getValue());
        return statement.update();
    }

    /** Returns the number of rows changed: zero when the scope or expected status no longer matches. */
    public int changeStatus(AppointmentScope scope, Collection<String> from, String to, UUID specialistId,
                            boolean clearSpecialist, String consumerReason, boolean setConsumerReason, String actorRole) {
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
    }
}
