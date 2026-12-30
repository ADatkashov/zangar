package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import tools.jackson.databind.ObjectMapper;
import com.zangar.homeservices.marketing.application.AutomationModels.AutomationView;
import com.zangar.homeservices.marketing.application.AutomationModels.Definition;
import com.zangar.homeservices.marketing.application.AutomationModels.VersionView;

/** Scenarios, their versions and the emergency stop. */
@Repository
public class AutomationRepository {
    private static final String VIEW = """
            SELECT a.id, a.name, a.enabled, a.published_version,
                   (SELECT v.version FROM mkt_automation_version v WHERE v.automation_id = a.id AND v.state = 'draft'), a.updated_at
            FROM mkt_automation a""";

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    AutomationRepository(JdbcClient jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    public void insert(UUID id, String name, String actor) {
        jdbc.sql("INSERT INTO mkt_automation (id, name, created_by) VALUES (:id, :n, :a)").param("id", id).param("n", name).param("a", actor).update();
    }

    public Optional<AutomationView> find(UUID id) {
        return jdbc.sql(VIEW + " WHERE a.id = :id").param("id", id).query((rs, n) -> view(rs)).optional();
    }

    public List<AutomationView> list() {
        return jdbc.sql(VIEW + " ORDER BY a.created_at DESC LIMIT 200").query((rs, n) -> view(rs)).list();
    }

    public List<UUID> enabledIds() {
        return jdbc.sql("""
                SELECT a.id FROM mkt_automation a WHERE a.enabled
                  AND NOT (SELECT emergency_stop FROM mkt_automation_control WHERE id = 1) ORDER BY a.created_at""")
                .query(UUID.class).list();
    }

    /** Locks the scenario row, so concurrent edits and publications of one scenario are serialized. */
    public boolean lock(UUID id) {
        return jdbc.sql("SELECT id FROM mkt_automation WHERE id = :id FOR UPDATE").param("id", id).query(UUID.class).optional().isPresent();
    }

    public List<VersionView> versions(UUID id) {
        return jdbc.sql("""
                SELECT version, state, definition::text, created_by, created_at, published_by, published_at
                FROM mkt_automation_version WHERE automation_id = :id ORDER BY version DESC""")
                .param("id", id).query((rs, n) -> version(rs)).list();
    }

    public Optional<VersionView> version(UUID id, int version) {
        return jdbc.sql("""
                SELECT version, state, definition::text, created_by, created_at, published_by, published_at
                FROM mkt_automation_version WHERE automation_id = :id AND version = :v""")
                .param("id", id).param("v", version).query((rs, n) -> version(rs)).optional();
    }

    /** Updates the draft, or creates the next version when the latest one is published. */
    public void saveDraft(UUID id, Definition definition, String actor) {
        String json = mapper.writeValueAsString(definition);
        int updated = jdbc.sql("""
                UPDATE mkt_automation_version SET definition = CAST(:d AS jsonb), created_by = :a, created_at = current_timestamp
                WHERE automation_id = :id AND state = 'draft'""").param("d", json).param("a", actor).param("id", id).update();
        if (updated == 0) {
            jdbc.sql("""
                    INSERT INTO mkt_automation_version (automation_id, version, definition, created_by)
                    SELECT :id, coalesce(max(version), 0) + 1, CAST(:d AS jsonb), :a FROM mkt_automation_version WHERE automation_id = :id""")
                    .param("id", id).param("d", json).param("a", actor).update();
        }
        touch(id);
    }

    public void publish(UUID id, int version, String actor) {
        jdbc.sql("""
                UPDATE mkt_automation_version SET state = 'published', published_by = :a, published_at = current_timestamp
                WHERE automation_id = :id AND version = :v AND state = 'draft'""").param("a", actor).param("id", id).param("v", version).update();
        jdbc.sql("UPDATE mkt_automation SET published_version = :v, updated_at = current_timestamp WHERE id = :id")
                .param("v", version).param("id", id).update();
    }

    public void setEnabled(UUID id, boolean enabled) {
        jdbc.sql("UPDATE mkt_automation SET enabled = :e, updated_at = current_timestamp WHERE id = :id").param("e", enabled).param("id", id).update();
    }

    public boolean emergencyStop() {
        return jdbc.sql("SELECT emergency_stop FROM mkt_automation_control WHERE id = 1").query(Boolean.class).single();
    }

    public void setEmergencyStop(boolean stop, String actor) {
        jdbc.sql("UPDATE mkt_automation_control SET emergency_stop = :s, updated_by = :a, updated_at = current_timestamp WHERE id = 1")
                .param("s", stop).param("a", actor).update();
    }

    private void touch(UUID id) {
        jdbc.sql("UPDATE mkt_automation SET updated_at = current_timestamp WHERE id = :id").param("id", id).update();
    }

    private static AutomationView view(ResultSet rs) throws SQLException {
        return new AutomationView(rs.getObject(1, UUID.class), rs.getString(2), rs.getBoolean(3), rs.getObject(4, Integer.class),
                rs.getObject(5, Integer.class), WireTime.iso(rs.getObject(6, OffsetDateTime.class)));
    }

    private VersionView version(ResultSet rs) throws SQLException {
        return new VersionView(rs.getInt(1), rs.getString(2), mapper.readValue(rs.getString(3), Definition.class), rs.getString(4),
                WireTime.iso(rs.getObject(5, OffsetDateTime.class)), rs.getString(6), WireTime.isoOrNull(rs.getObject(7, OffsetDateTime.class)));
    }
}
