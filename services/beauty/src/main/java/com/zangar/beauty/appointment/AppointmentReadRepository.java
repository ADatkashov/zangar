package com.zangar.beauty.appointment;

import com.zangar.beauty.web.ApiException;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Separate audience queries preserve their row predicates and cancellation reason visibility. */
@Repository
class AppointmentReadRepository {
    private final JdbcClient jdbc;

    AppointmentReadRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    Optional<AppointmentViews.AppointmentView> byIdempotency(String consumer, String key) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM
                        + "WHERE a.consumer_subject = :consumer AND a.idempotency_key = :key")
                .param("consumer", consumer)
                .param("key", key)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", true))
                .optional();
    }

    List<AppointmentViews.AppointmentView> consumerAppointments(String consumer, String language, String status) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE a.consumer_subject = :consumer
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT 200
                        """)
                .param("consumer", consumer)
                .param("status", status)
                .query((rs, i) -> AppointmentViews.map(rs, language, true))
                .list();
    }

    List<AppointmentViews.AppointmentView> partnerAppointments(UUID partnerId, String status) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE a.partner_id = :partner
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start, a.id LIMIT 200
                        """)
                .param("partner", partnerId)
                .param("status", status)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .list();
    }

    List<AppointmentViews.AppointmentView> proAppointments(UUID specialistId) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE a.specialist_id = :specialist
                          AND a.status IN ('assigned','accepted','in_progress','completed','no_show')
                        ORDER BY a.slot_start, a.id LIMIT 200
                        """)
                .param("specialist", specialistId)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .list();
    }

    List<AppointmentViews.AppointmentView> controlAppointments(UUID partnerId, String status) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + """
                        WHERE (CAST(:partner AS uuid) IS NULL OR a.partner_id = :partner)
                          AND (CAST(:status AS text) IS NULL OR a.status = :status)
                        ORDER BY a.slot_start DESC, a.id LIMIT 200
                        """)
                .param("partner", partnerId)
                .param("status", status)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .list();
    }

    AppointmentViews.AppointmentView controlAppointment(UUID id) {
        return jdbc.sql("SELECT " + AppointmentViews.COLUMNS + " " + AppointmentViews.FROM + "WHERE a.id = :id")
                .param("id", id)
                .query((rs, i) -> AppointmentViews.map(rs, "ru", false))
                .optional()
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }
}
