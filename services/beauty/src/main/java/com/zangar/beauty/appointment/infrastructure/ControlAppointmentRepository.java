package com.zangar.beauty.appointment.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.appointment.domain.AppointmentHistoryEntry;
import com.zangar.beauty.appointment.domain.AppointmentView;
import com.zangar.beauty.appointment.domain.ControlAppointmentFilter;
import com.zangar.beauty.catalog.domain.Languages;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Platform-wide registry reads of Control. */
@Repository
public class ControlAppointmentRepository {
    private static final String WHERE = """
            WHERE (CAST(:partner AS uuid) IS NULL OR a.partner_id = :partner)
              AND (CAST(:status AS text) IS NULL OR a.status = :status)
              AND (CAST(:city AS text) IS NULL OR a.city = :city)
              AND (CAST(:from AS date) IS NULL OR (a.slot_start AT TIME ZONE pt.timezone)::date >= :from)
              AND (CAST(:to AS date) IS NULL OR (a.slot_start AT TIME ZONE pt.timezone)::date <= :to)
              AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)
            """;

    private final Shards shards;
    private final JdbcClient jdbc;
    private final AppointmentItemRows items;

    ControlAppointmentRepository(JdbcClient jdbc, AppointmentItemRows items, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
        this.items = items;
    }

    public long count(ControlAppointmentFilter filter) {
        return bind(jdbc.sql("SELECT count(*) " + AppointmentRows.FROM + WHERE), filter).query(Long.class).single();
    }

    public List<AppointmentView> page(ControlAppointmentFilter filter, int limit, long offset) {
        return items.attach(bind(jdbc.sql("SELECT " + AppointmentRows.COLUMNS + " " + AppointmentRows.FROM + WHERE
                        + "ORDER BY a.slot_start DESC, a.id LIMIT :limit OFFSET :offset"), filter)
                .param("limit", limit)
                .param("offset", offset)
                .query((rs, i) -> AppointmentRows.map(rs, Languages.DEFAULT, false))
                .list(), Languages.DEFAULT);
    }

    /** The consumer's cancel reason and every actor subject stay out. */
    public List<AppointmentHistoryEntry> history(UUID appointmentId) {
        return jdbc.sql("""
                        SELECT actor_role, action, from_status, to_status,
                               CASE WHEN action = 'reschedule' THEN detail END AS detail, created_at
                        FROM appointment_event WHERE appointment_id = :id ORDER BY id
                        """)
                .param("id", appointmentId)
                .query((rs, i) -> new AppointmentHistoryEntry(rs.getString("actor_role"), rs.getString("action"),
                        rs.getString("from_status"), rs.getString("to_status"), rs.getString("detail"),
                        rs.getObject("created_at", OffsetDateTime.class)))
                .list();
    }

    private JdbcClient.StatementSpec bind(JdbcClient.StatementSpec statement, ControlAppointmentFilter filter) {
        return statement.param("partner", filter.partnerId()).param("status", filter.status())
                .param("city", filter.city()).param("from", filter.from()).param("to", filter.to())
                .param("elsewhere", shards.elsewhere());
    }
}
