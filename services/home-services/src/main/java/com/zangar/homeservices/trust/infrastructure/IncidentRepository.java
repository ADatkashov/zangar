package com.zangar.homeservices.trust.infrastructure;

import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.trust.application.TrustDtos.Count;
import com.zangar.homeservices.trust.application.TrustDtos.IncidentView;
import com.zangar.homeservices.trust.application.TrustDtos.TimelineEntry;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** {@code security_incident} and its append-only timeline. */
@Repository
public class IncidentRepository {
    private static final String WHERE = """
             WHERE (CAST(:status AS text) IS NULL OR status = :status) AND (CAST(:severity AS text) IS NULL OR severity = :severity)
               AND (CAST(:category AS text) IS NULL OR category = :category)""";

    private final JdbcClient db;

    IncidentRepository(JdbcClient db) {
        this.db = db;
    }

    public boolean cityExists(UUID city) {
        return db.sql("SELECT EXISTS (SELECT 1 FROM city WHERE id = :id)").param("id", city).query(Boolean.class).single();
    }

    public void insert(UUID id, String title, String category, String severity, UUID city, String actor) {
        db.sql("""
                INSERT INTO security_incident (id, title, category, severity, status, city_id, created_by)
                VALUES (:id, :title, :category, :severity, 'OPEN', :city, :actor)""")
                .param("id", id).param("title", title).param("category", category).param("severity", severity)
                .param("city", city).param("actor", actor).update();
    }

    public Optional<IncidentView> find(UUID id) {
        return db.sql("SELECT * FROM security_incident WHERE id = :id").param("id", id).query((rs, i) -> view(rs)).optional();
    }

    /** 0 when the stored version is no longer {@code version}. */
    public int update(IncidentView next, int version) {
        return db.sql("""
                UPDATE security_incident SET severity = :severity, status = :status, assignee_subject = :assignee,
                       version = version + 1, updated_at = clock_timestamp()
                WHERE id = :id AND version = :version""")
                .param("severity", next.severity()).param("status", next.status()).param("assignee", next.assignee())
                .param("id", next.id()).param("version", version).update();
    }

    public void append(UUID incident, String kind, String from, String to, String reason, String actor) {
        db.sql("""
                INSERT INTO security_incident_event (incident_id, kind, from_value, to_value, reason, actor_subject)
                VALUES (:i, :kind, :from, :to, :reason, :actor)""")
                .param("i", incident).param("kind", kind).param("from", from).param("to", to).param("reason", reason)
                .param("actor", actor).update();
    }

    public List<TimelineEntry> timeline(UUID incident) {
        return db.sql("SELECT * FROM security_incident_event WHERE incident_id = :i ORDER BY id").param("i", incident)
                .query((rs, n) -> new TimelineEntry(rs.getLong("id"), rs.getString("kind"), rs.getString("from_value"),
                        rs.getString("to_value"), rs.getString("reason"), rs.getString("actor_subject"), time(rs, "created_at"))).list();
    }

    public long count(String status, String severity, String category) {
        return db.sql("SELECT count(*) FROM security_incident " + WHERE).param("status", status).param("severity", severity)
                .param("category", category).query(Long.class).single();
    }

    public List<IncidentView> page(String status, String severity, String category, int limit, int offset) {
        return db.sql("SELECT * FROM security_incident " + WHERE + " ORDER BY created_at DESC, id LIMIT :n OFFSET :o")
                .param("status", status).param("severity", severity).param("category", category)
                .param("n", limit).param("o", offset).query((rs, i) -> view(rs)).list();
    }

    public List<Count> openBySeverity() {
        return db.sql("SELECT severity, count(*) AS n FROM security_incident WHERE status NOT IN ('RESOLVED', 'CLOSED') GROUP BY 1 ORDER BY 1")
                .query((rs, i) -> new Count(rs.getString("severity"), rs.getLong("n"))).list();
    }

    private static IncidentView view(ResultSet rs) throws SQLException {
        return new IncidentView(rs.getObject("id", UUID.class), rs.getString("title"), rs.getString("category"),
                rs.getString("severity"), rs.getString("status"), rs.getString("assignee_subject"),
                rs.getObject("city_id", UUID.class), rs.getInt("version"), rs.getString("created_by"),
                time(rs, "created_at"), time(rs, "updated_at"));
    }

    private static String time(ResultSet rs, String column) throws SQLException {
        return WireTime.iso(rs.getObject(column, OffsetDateTime.class));
    }
}
