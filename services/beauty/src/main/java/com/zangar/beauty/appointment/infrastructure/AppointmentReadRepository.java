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
    private final AppointmentItemRows items;

    AppointmentReadRepository(JdbcClient jdbc, AppointmentItemRows items) {
        this.jdbc = jdbc;
        this.items = items;
    }

    private Optional<AppointmentView> findScoped(AppointmentScope scope, String language, boolean includeReason) {
        var statement = jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + "WHERE " + scope.where());
        for (var e : scope.params().entrySet()) statement = statement.param(e.getKey(), e.getValue());
        return items.attach(statement.query((rs, i) -> AppointmentRows.map(rs, language, includeReason)).optional(), language);
    }

    public AppointmentView requiredScoped(AppointmentScope scope, String language, boolean includeReason) {
        return findScoped(scope, language, includeReason)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }

    public Optional<AppointmentView> byIdempotency(String consumer, String key) {
        return items.attach(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM
                        + "WHERE a.consumer_subject = :consumer AND a.idempotency_key = :key")
                .param("consumer", consumer)
                .param("key", key)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, true))
                .optional(), Languages.DEFAULT);
    }

    /** The fingerprint of the original request; null for bookings made before it was stored. */
    public Optional<String> fingerprint(String consumer, String key) {
        return jdbc.sql("SELECT request_fingerprint FROM appointment_request WHERE consumer_subject = :consumer "
                        + "AND idempotency_key = :key AND request_fingerprint IS NOT NULL")
                .param("consumer", consumer)
                .param("key", key)
                .query(String.class)
                .optional();
    }

    public List<AppointmentView> consumerAppointments(String consumer, String language, String status) {
        return items.attach(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE a.consumer_subject = :consumer
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("consumer", consumer)
                .param("status", status)
                .query((rs, i) -> AppointmentRows.map(rs, language, true))
                .list(), language);
    }

    public List<AppointmentView> partnerAppointments(UUID partnerId, String status) {
        return items.attach(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE a.partner_id = :partner
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("partner", partnerId)
                .param("status", status)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .list(), Languages.DEFAULT);
    }

    public List<AppointmentView> proAppointments(UUID specialistId) {
        return items.attach(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE a.specialist_id = :specialist
                          AND a.status IN ('assigned','accepted','in_progress','completed','no_show')
                        ORDER BY a.slot_start, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("specialist", specialistId)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .list(), Languages.DEFAULT);
    }

    public List<AppointmentView> controlAppointments(UUID partnerId, String status) {
        return items.attach(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + """
                        WHERE (CAST(:partner AS uuid) IS NULL OR a.partner_id = :partner)
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT :limit
                        """)
                .param("limit", ListLimits.MAX_ROWS)
                .param("partner", partnerId)
                .param("status", status)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .list(), Languages.DEFAULT);
    }

    public AppointmentView controlAppointment(UUID id) {
        return items.attach(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + "WHERE a.id = :id")
                .param("id", id)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .optional(), Languages.DEFAULT)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }
}
