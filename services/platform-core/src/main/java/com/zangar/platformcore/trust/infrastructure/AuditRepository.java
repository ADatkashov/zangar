package com.zangar.platformcore.trust.infrastructure;

import com.zangar.platformcore.trust.application.AuditQuery;
import com.zangar.platformcore.trust.application.AuditRecord;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import org.springframework.boot.autoconfigure.condition.ConditionalOnProperty;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

@Repository
@ConditionalOnProperty(name = "zangar.core.trust.enabled", havingValue = "true")
public class AuditRepository {
    private final JdbcTemplate jdbc;

    AuditRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** Serialises arrivals and the erasure of one subject until the transaction ends. */
    public void lockSubject(String subjectHash) {
        jdbc.query("SELECT pg_advisory_xact_lock(hashtextextended('trust:' || ?, 0))", rs -> { }, subjectHash);
    }

    public String pseudonymOf(String subjectHash) {
        return jdbc.queryForList("SELECT pseudonym FROM trust_erased_subject WHERE subject_hash = ?", String.class,
                subjectHash).stream().findFirst().orElse(null);
    }

    /** False when the source row is already held. */
    public boolean append(AuditRecord record) {
        return jdbc.update("""
                INSERT INTO trust_audit_event (source_domain, source_shard, source_event_id, type, occurred_at,
                    actor_subject, actor_role, action, resource_type, resource_id, city_id, correlation_id, result,
                    reason_code, severity)
                VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (source_domain, source_shard, source_event_id) DO NOTHING""",
                record.domain(), record.shard(), record.sourceEventId(), record.type(),
                Timestamp.from(record.occurredAt()), record.actor(), record.actorRole(), record.action(),
                record.resourceType(), record.resourceId(), record.cityId(), record.correlationId(), record.result(),
                record.reasonCode(), record.severity()) == 1;
    }

    /** Marks the subject erased and replaces it wherever the audit holds it. Repeating it changes nothing. */
    public void erase(String subjectHash, String subject, String pseudonym) {
        jdbc.update("INSERT INTO trust_erased_subject (subject_hash, pseudonym) VALUES (?, ?) "
                + "ON CONFLICT (subject_hash) DO NOTHING", subjectHash, pseudonym);
        String held = pseudonymOf(subjectHash);
        jdbc.update("UPDATE trust_audit_event SET actor_subject = ? WHERE actor_subject = ?", held, subject);
        jdbc.update("UPDATE trust_audit_event SET resource_id = ? WHERE resource_id = ?", held, subject);
    }

    public List<AuditRecord> find(AuditQuery query, int limit) {
        List<Object> args = new ArrayList<>();
        StringBuilder where = where(query, args);
        if (query.beforeId() != null) {
            where.append(" AND (occurred_at, id) < (SELECT occurred_at, id FROM trust_audit_event WHERE id = ?)");
            args.add(query.beforeId());
        }
        args.add(limit);
        return jdbc.query("SELECT * FROM trust_audit_event" + where + " ORDER BY occurred_at DESC, id DESC LIMIT ?",
                (rs, i) -> read(rs), args.toArray());
    }

    public record Total(String domain, String type, String result, String severity, long count) { }

    public List<Total> totals(AuditQuery query) {
        List<Object> args = new ArrayList<>();
        return jdbc.query("SELECT source_domain, type, result, severity, count(*) AS n FROM trust_audit_event"
                        + where(query, args) + " GROUP BY 1, 2, 3, 4 ORDER BY 1, 2, 3, 4",
                (rs, i) -> new Total(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getLong(5)), args.toArray());
    }

    /** One batch of expired records; the number removed. */
    public int purge(int days, int batch) {
        return jdbc.update("DELETE FROM trust_audit_event WHERE id IN (SELECT id FROM trust_audit_event "
                + "WHERE recorded_at < clock_timestamp() - ? * interval '1 day' ORDER BY recorded_at LIMIT ?)",
                days, batch);
    }

    /** Column names come from this method only; every value is a parameter. */
    private static StringBuilder where(AuditQuery query, List<Object> args) {
        StringBuilder where = new StringBuilder(" WHERE true");
        add(where, args, "source_domain = ?", query.domain());
        add(where, args, "source_shard = ?", query.shard());
        add(where, args, "type = ?", query.type());
        add(where, args, "severity = ?", query.severity());
        add(where, args, "result = ?", query.result());
        add(where, args, "actor_subject = ?", query.actor());
        add(where, args, "resource_type = ?", query.resourceType());
        add(where, args, "resource_id = ?", query.resourceId());
        add(where, args, "city_id = ?", query.cityId());
        add(where, args, "occurred_at >= ?", timestamp(query.from()));
        add(where, args, "occurred_at < ?", timestamp(query.to()));
        return where;
    }

    private static Timestamp timestamp(Instant instant) {
        return instant == null ? null : Timestamp.from(instant);
    }

    private static void add(StringBuilder where, List<Object> args, String condition, Object value) {
        if (value != null) {
            where.append(" AND ").append(condition);
            args.add(value);
        }
    }

    private static AuditRecord read(ResultSet rs) throws SQLException {
        return new AuditRecord(rs.getLong("id"), rs.getString("source_domain"), rs.getString("source_shard"),
                rs.getString("source_event_id"), rs.getString("type"), rs.getTimestamp("occurred_at").toInstant(),
                rs.getTimestamp("recorded_at").toInstant(), rs.getString("actor_subject"), rs.getString("actor_role"),
                rs.getString("action"), rs.getString("resource_type"), rs.getString("resource_id"),
                rs.getObject("city_id", UUID.class), rs.getString("correlation_id"), rs.getString("result"),
                rs.getString("reason_code"), rs.getString("severity"));
    }
}
