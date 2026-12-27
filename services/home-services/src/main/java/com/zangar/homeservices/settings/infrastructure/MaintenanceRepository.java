package com.zangar.homeservices.settings.infrastructure;

import com.zangar.homeservices.settings.application.MaintenanceModels.JournalEntry;
import com.zangar.homeservices.settings.application.MaintenanceModels.Row;
import com.zangar.homeservices.web.ControlAudit;
import java.time.OffsetDateTime;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.stereotype.Repository;

/** The single platform_maintenance row and its audit journal. */
@Repository
public class MaintenanceRepository {
    private final JdbcClient jdbc;

    MaintenanceRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Row row() {
        return jdbc.sql("SELECT enabled, message, window_starts_at, window_ends_at, window_reason, updated_at, updated_by FROM platform_maintenance WHERE id = 1")
                .query((rs, n) -> new Row(rs.getBoolean(1), rs.getString(2), rs.getObject(3, OffsetDateTime.class), rs.getObject(4, OffsetDateTime.class),
                        rs.getString(5), rs.getObject(6, OffsetDateTime.class), rs.getString(7))).single();
    }

    public List<JournalEntry> journal() {
        return jdbc.sql("""
                SELECT created_at, action, actor_subject FROM control_configuration_event WHERE action LIKE 'settings.maintenance.%'
                ORDER BY id DESC LIMIT 20""")
                .query((rs, n) -> new JournalEntry(rs.getObject(1, OffsetDateTime.class).toString(), rs.getString(2), rs.getString(3))).list();
    }

    public void setMode(String actor, boolean enabled, String m) {
        jdbc.sql("UPDATE platform_maintenance SET enabled = :e, message = :m, updated_by = :a, updated_at = current_timestamp WHERE id = 1")
                .param("e", enabled).param("m", m).param("a", actor).update();
    }

    public void setWindow(String actor, OffsetDateTime from, OffsetDateTime to, String reason) {
        jdbc.sql("UPDATE platform_maintenance SET window_starts_at = :f, window_ends_at = :t, window_reason = :r, updated_by = :a, updated_at = current_timestamp WHERE id = 1")
                .param("f", from).param("t", to).param("r", reason).param("a", actor).update();
    }

    public void clearWindow(String actor) {
        jdbc.sql("UPDATE platform_maintenance SET window_starts_at = NULL, window_ends_at = NULL, window_reason = NULL, updated_by = :a, updated_at = current_timestamp WHERE id = 1")
                .param("a", actor).update();
    }

    public void audit(Jwt actor, String action) {
        ControlAudit.record(jdbc, actor, action, "platform");
    }
}
