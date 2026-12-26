package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Separate audience queries preserve their row predicates and cancellation reason visibility. */
@Repository
public class AppointmentReadRepository {
    private final JdbcClient jdbc;

    AppointmentReadRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    private Optional<AppointmentView> findScoped(AppointmentScope scope, String language, boolean includeReason) {
        var statement = jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + "WHERE " + scope.where());
        for (var e : scope.params().entrySet()) statement = statement.param(e.getKey(), e.getValue());
        return statement.query((rs, i) -> AppointmentRows.map(rs, language, includeReason)).optional();
    }

    public AppointmentView requiredScoped(AppointmentScope scope, String language, boolean includeReason) {
        return findScoped(scope, language, includeReason)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }

    public Optional<AppointmentView> byIdempotency(String consumer, String key) {
        return jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM
                        + "WHERE a.consumer_subject = :consumer AND a.idempotency_key = :key")
                .param("consumer", consumer)
                .param("key", key)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, true))
                .optional();
    }

    public List<AppointmentView> consumerAppointments(String consumer, String language, String status) {
        return jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE a.consumer_subject = :consumer
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("consumer", consumer)
                .param("status", status)
                .query((rs, i) -> AppointmentRows.map(rs, language, true))
                .list();
    }

    public List<AppointmentView> partnerAppointments(UUID partnerId, String status) {
        return jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE a.partner_id = :partner
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("partner", partnerId)
                .param("status", status)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .list();
    }

    public List<AppointmentView> proAppointments(UUID specialistId) {
        return jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE a.specialist_id = :specialist
                          AND a.status IN ('assigned','accepted','in_progress','completed','no_show')
                        ORDER BY a.slot_start, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("specialist", specialistId)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .list();
    }

    public List<AppointmentView> controlAppointments(UUID partnerId, String status) {
        return jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE (CAST(:partner AS uuid) IS NULL OR a.partner_id = :partner)
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("partner", partnerId)
                .param("status", status)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .list();
    }

    public AppointmentView controlAppointment(UUID id) {
        return jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + "WHERE a.id = :id")
                .param("id", id)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }
}
