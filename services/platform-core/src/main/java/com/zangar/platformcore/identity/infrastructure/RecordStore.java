package com.zangar.platformcore.identity.infrastructure;

import com.zangar.globaldata.Json;
import com.zangar.platformcore.identity.domain.IdentityRecord;
import com.zangar.platformcore.identity.domain.RecordKind;
import java.sql.Timestamp;
import java.time.Instant;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import org.springframework.jdbc.core.JdbcTemplate;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.node.ObjectNode;

/** {@code identity_record}: what each domain last said, and the merged views of it. */
public class RecordStore {
    /** A record as stored; the subject is null only for a removal nothing was known about. */
    public record Stored(String id, String subject, ObjectNode payload) { }

    private final JdbcTemplate jdbc;

    public RecordStore(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    /** One identity writer at a time: merges read several rows, and the stream serialises publications anyway. */
    public void lock() {
        jdbc.query("SELECT pg_advisory_xact_lock(hashtextextended('core.identity', 0))", rs -> { });
    }

    public void save(String source, IdentityRecord record) {
        upsert(source, record.kind(), record.id(), record.subject(), record.payload(), record.changedAt(), false);
    }

    /** A device removal stays as a marker; other records simply go. */
    public void remove(String source, RecordKind kind, String id, Instant at) {
        if (kind == RecordKind.DEVICE) {
            upsert(source, kind, id, subjectOf(source, kind, id).orElse(null),
                    tools.jackson.databind.node.JsonNodeFactory.instance.objectNode(), at, true);
        } else {
            jdbc.update("DELETE FROM identity_record WHERE source = ? AND kind = ? AND record_id = ?", source,
                    kind.code(), id);
        }
    }

    private void upsert(String source, RecordKind kind, String id, String subject, ObjectNode payload, Instant at,
            boolean removed) {
        jdbc.update("""
                INSERT INTO identity_record (source, kind, record_id, subject, payload, changed_at, removed)
                VALUES (?, ?, ?, ?, ?::jsonb, ?, ?) ON CONFLICT (source, kind, record_id) DO UPDATE SET
                    subject = excluded.subject, payload = excluded.payload, changed_at = excluded.changed_at,
                    removed = excluded.removed, updated_at = current_timestamp""",
                source, kind.code(), id, subject, payload.toString(), Timestamp.from(at), removed);
    }

    public Optional<String> subjectOf(String source, RecordKind kind, String id) {
        return jdbc.queryForList("SELECT subject FROM identity_record WHERE source = ? AND kind = ? "
                + "AND record_id = ? AND subject IS NOT NULL", String.class, source, kind.code(), id)
                .stream().findFirst();
    }

    /** Installations whose winner may change when this one does: itself and every one that held one of its tokens. */
    public List<String> deviceNeighbours(String id) {
        return jdbc.queryForList("""
                SELECT ?::text UNION SELECT record_id FROM identity_record WHERE kind = 'device'
                    AND payload ->> 'token' IN (SELECT payload ->> 'token' FROM identity_record
                        WHERE kind = 'device' AND record_id = ? AND NOT removed)""", String.class, id, id);
    }

    /**
     * The registration of an installation that counts: the one seen last among the domains (a removal wins a tie),
     * unless another installation was seen with the same token later.
     */
    public Optional<Stored> device(String id) {
        return jdbc.query("""
                WITH rivals AS (
                    SELECT record_id FROM identity_record WHERE kind = 'device' AND payload ->> 'token' IN
                        (SELECT payload ->> 'token' FROM identity_record WHERE kind = 'device' AND record_id = ?)
                    UNION SELECT ?),
                latest AS (
                    SELECT DISTINCT ON (record_id) record_id, subject, payload, changed_at, removed
                    FROM identity_record WHERE kind = 'device' AND record_id IN (SELECT record_id FROM rivals)
                    ORDER BY record_id, changed_at DESC, removed DESC, source)
                SELECT d.record_id, d.subject, d.payload::text FROM latest d
                WHERE d.record_id = ? AND NOT d.removed AND NOT EXISTS (SELECT 1 FROM latest o
                    WHERE o.record_id <> d.record_id AND o.payload ->> 'token' = d.payload ->> 'token'
                        AND (o.changed_at > d.changed_at OR (o.changed_at = d.changed_at AND o.record_id < d.record_id)))""",
                this::stored, id, id, id).stream().findFirst();
    }

    private Stored stored(java.sql.ResultSet rs, int row) throws java.sql.SQLException {
        return new Stored(rs.getString(1), rs.getString(2), (ObjectNode) Json.parse(rs.getString(3)));
    }

    /** The newest profile; {@code id} is here the domain that reported it. */
    public Optional<Stored> profile(String subject) {
        return jdbc.query("SELECT source, subject, payload::text FROM identity_record WHERE kind = 'profile' "
                + "AND subject = ? ORDER BY changed_at DESC, source LIMIT 1", this::stored, subject)
                .stream().findFirst();
    }

    /** Whether a domain has a relationship with a person: it reported a record or an act of theirs. */
    public boolean relates(String domain, String subject) {
        return jdbc.queryForObject("""
                SELECT EXISTS (SELECT 1 FROM identity_record WHERE source = ? AND subject = ? AND NOT removed)
                    OR EXISTS (SELECT 1 FROM identity_choice WHERE source = ? AND subject = ?)""",
                Boolean.class, domain, subject, domain, subject);
    }

    public boolean registered(String domain, String deviceId, String subject) {
        return jdbc.queryForObject("SELECT EXISTS (SELECT 1 FROM identity_record WHERE source = ? "
                + "AND kind = 'device' AND record_id = ? AND subject = ? AND NOT removed)",
                Boolean.class, domain, deviceId, subject);
    }

    public List<String> activeOperatorDomains(String subject) {
        return jdbc.queryForList("SELECT source FROM identity_record WHERE kind = 'operator' AND subject = ? "
                + "AND payload ->> 'active' = 'true'", String.class, subject);
    }

    public Map<String, ObjectNode> operatorRoles(String subject) {
        Map<String, ObjectNode> roles = new LinkedHashMap<>();
        jdbc.query("SELECT source, payload::text FROM identity_record WHERE kind = 'operator' AND subject = ? "
                        + "ORDER BY source", rs -> {
                    roles.put(rs.getString(1), (ObjectNode) Json.parse(rs.getString(2)));
                }, subject);
        return roles;
    }

    /** Per audience the latest preference; between equally new ones the one that allows fewer messages. */
    public List<JsonNode> deliveryPrefs(String subject) {
        return jdbc.query("""
                SELECT DISTINCT ON (payload ->> 'audience') payload::text FROM identity_record
                WHERE kind = 'delivery_pref' AND subject = ?
                ORDER BY payload ->> 'audience', changed_at DESC, (payload ->> 'maxPerWeek')::int, source""",
                (rs, i) -> Json.parse(rs.getString(1)), subject);
    }

    public Optional<Stored> address(String source, String id) {
        return jdbc.query("SELECT record_id, subject, payload::text FROM identity_record WHERE source = ? "
                + "AND kind = 'address' AND record_id = ?", this::stored, source, id).stream().findFirst();
    }

    /** (source, record id) pairs of one kind held for a subject. */
    public List<String[]> ofSubject(String subject, RecordKind kind) {
        return jdbc.query("SELECT source, record_id FROM identity_record WHERE subject = ? AND kind = ? "
                + "ORDER BY record_id, source", (rs, i) -> new String[] {rs.getString(1), rs.getString(2)},
                subject, kind.code());
    }

    /**
     * Every row of an erased person goes. Their registrations become anonymous removal markers, and so do older ones
     * with the same token: otherwise an older owner of the installation would receive on it again.
     */
    public void deleteSubject(String subject) {
        jdbc.update("""
                UPDATE identity_record r SET removed = true, subject = NULL, payload = '{}'::jsonb,
                    updated_at = current_timestamp
                FROM identity_record e WHERE e.kind = 'device' AND e.subject = ? AND NOT e.removed
                    AND r.kind = 'device' AND NOT r.removed AND r.payload ->> 'token' = e.payload ->> 'token'
                    AND r.changed_at <= e.changed_at""", subject);
        jdbc.update("UPDATE identity_record SET subject = NULL WHERE subject = ? AND removed", subject);
        jdbc.update("DELETE FROM identity_record WHERE subject = ?", subject);
    }

    /** One page of a domain's records in byte order, for reconciliation. */
    public Map<String, JsonNode> range(String source, RecordKind kind, String after, String upTo) {
        Map<String, JsonNode> records = new LinkedHashMap<>();
        jdbc.query("SELECT record_id, payload::text FROM identity_record WHERE source = ? AND kind = ? "
                        + "AND NOT removed AND record_id COLLATE \"C\" > ? AND (?::text IS NULL OR record_id "
                        + "COLLATE \"C\" <= ?) ORDER BY record_id COLLATE \"C\"",
                rs -> {
                    records.put(rs.getString(1), Json.parse(rs.getString(2)));
                }, source, kind.code(), after, upTo, upTo);
        return records;
    }

    /** Removal markers past retention, with the older rows they were hiding. */
    public int purgeRemoved(long olderThanSeconds) {
        return jdbc.update("""
                WITH expired AS (SELECT record_id, max(changed_at) AS changed_at FROM identity_record
                    WHERE kind = 'device' AND removed AND updated_at < clock_timestamp() - ? * interval '1 second'
                    GROUP BY record_id)
                DELETE FROM identity_record r USING expired e
                WHERE r.kind = 'device' AND r.record_id = e.record_id AND r.changed_at <= e.changed_at""",
                olderThanSeconds);
    }
}
