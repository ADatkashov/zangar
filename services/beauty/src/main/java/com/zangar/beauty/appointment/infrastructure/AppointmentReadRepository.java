package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ListSlice;
import com.zangar.beauty.appointment.domain.ListWindow;
import com.zangar.beauty.catalog.domain.Languages;
import com.zangar.beauty.web.ApiException;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Separate audience queries preserve their row predicates and cancellation reason visibility. */
@Repository
public class AppointmentReadRepository {
    private final Shards shards;
    private final JdbcClient jdbc;
    private final AppointmentItemRows items;

    AppointmentReadRepository(JdbcClient jdbc, AppointmentItemRows items, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
        this.items = items;
    }

    private Optional<AppointmentView> findScoped(AppointmentScope scope, String language, boolean includeReason) {
        var statement = jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + "WHERE " + scope.where());
        for (var e : scope.params().entrySet()) statement = statement.param(e.getKey(), e.getValue());
        return items.attach(statement.query((rs, i) -> AppointmentRows.map(rs, language, includeReason, scope.salonSide())).optional(), language);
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

    private static final String WINDOW = """
              AND (CAST(:status AS text) IS NULL OR a.status = :status)
              AND (CAST(:from AS date) IS NULL OR (a.slot_start AT TIME ZONE pt.timezone)::date >= CAST(:from AS date))
              AND (CAST(:to AS date) IS NULL OR (a.slot_start AT TIME ZONE pt.timezone)::date <= CAST(:to AS date))
            """;

    /** Newest first, unless a start date asks for the visits that follow it. */
    public ListSlice<AppointmentView> consumerAppointments(String consumer, String language, String status, ListWindow window) {
        return slice("a.consumer_subject = :owner AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)", consumer, status, window, language, true, false, false);
    }

    /** Ascending by time; without a start date the newest page is selected, never the oldest. */
    public ListSlice<AppointmentView> partnerAppointments(UUID partnerId, String status, ListWindow window) {
        return slice("a.partner_id = :owner", partnerId, status, window, Languages.DEFAULT, false, true, true);
    }

    public ListSlice<AppointmentView> proAppointments(UUID specialistId, String status, ListWindow window) {
        return slice("a.specialist_id = :owner AND a.status IN ('assigned','accepted','in_progress','completed','no_show')",
                specialistId, status, window, Languages.DEFAULT, false, true, true);
    }

    private ListSlice<AppointmentView> slice(String owner, Object ownerId, String status, ListWindow window,
                                             String language, boolean includeReason, boolean ascendingResult,
                                             boolean salonSide) {
        String order = window.forward() ? "a.slot_start, a.id" : "a.slot_start DESC, a.id";
        var query = jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM
                        + "WHERE " + owner + " " + WINDOW + "ORDER BY " + order + " LIMIT :limit OFFSET :offset");
        if (owner.contains(":elsewhere")) query = query.param("elsewhere", shards.elsewhere());
        List<AppointmentView> rows = new ArrayList<>(query
                .param("owner", ownerId)
                .param("status", status)
                .param("from", window.from())
                .param("to", window.to())
                .param("limit", window.size() + 1)
                .param("offset", window.offset())
                .query((rs, i) -> AppointmentRows.map(rs, language, includeReason, salonSide))
                .list());
        boolean hasNext = rows.size() > window.size();
        if (hasNext) rows.removeLast();
        if (ascendingResult != window.forward()) Collections.reverse(rows);
        return new ListSlice<>(items.attach(rows, language), hasNext);
    }

    public AppointmentView controlAppointment(UUID id) {
        return items.attach(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + "WHERE a.id = :id")
                .param("id", id)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .optional(), Languages.DEFAULT)
                .orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "appointment_not_found", "Appointment not found"));
    }
}
