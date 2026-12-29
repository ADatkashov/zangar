package com.zangar.homeservices.trust.infrastructure;

import com.zangar.homeservices.shared.SecurityEvents;
import com.zangar.homeservices.shared.WireTime;
import com.zangar.homeservices.trust.application.TrustDtos.CityCount;
import com.zangar.homeservices.trust.application.TrustDtos.Count;
import com.zangar.homeservices.trust.application.TrustDtos.DayCount;
import com.zangar.homeservices.trust.application.TrustDtos.EventView;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The append-only security_event table. */
@Repository
public class SecurityEventRepository {
    public record Row(SecurityEvents.Event event, String actor, String role, String correlationId, String dedupeKey) {}

    /** Null fields do not filter. */
    public record Filter(String type, String severity, String result, String actor, String resourceType, String resourceId,
                         UUID cityId, OffsetDateTime from, OffsetDateTime to) {}

    private static final String WHERE = """
             WHERE (CAST(:type AS text) IS NULL OR e.type = :type) AND (CAST(:severity AS text) IS NULL OR e.severity = :severity)
               AND (CAST(:result AS text) IS NULL OR e.result = :result) AND (CAST(:actor AS text) IS NULL OR e.actor_subject = :actor)
               AND (CAST(:rtype AS text) IS NULL OR e.resource_type = :rtype) AND (CAST(:rid AS text) IS NULL OR e.resource_id = :rid)
               AND (CAST(:city AS uuid) IS NULL OR e.city_id = :city)
               AND (CAST(:from AS timestamptz) IS NULL OR e.occurred_at >= :from)
               AND (CAST(:to AS timestamptz) IS NULL OR e.occurred_at < :to)""";

    private final JdbcClient db;

    SecurityEventRepository(JdbcClient db) {
        this.db = db;
    }

    public void insert(Row row) {
        var e = row.event();
        db.sql("""
                INSERT INTO security_event (type, actor_subject, actor_role, action, resource_type, resource_id, city_id,
                                            correlation_id, result, reason_code, severity, dedupe_key)
                VALUES (:type, :actor, :role, :action, :rtype, :rid,
                        coalesce((SELECT s.city_id FROM specialist s WHERE s.id = CAST(:ref AS uuid)),
                                 (SELECT city_id_of(p.city) FROM partner p WHERE p.id = CAST(:ref AS uuid)),
                                 (SELECT c.id FROM city c WHERE c.id = CAST(:ref AS uuid))),
                        :correlation, :result, :reason, :severity, :dedupe)
                ON CONFLICT (dedupe_key) DO NOTHING""")
                .param("type", e.type().name().toLowerCase(java.util.Locale.ROOT)).param("actor", row.actor()).param("role", row.role())
                .param("action", e.action()).param("rtype", e.resourceType()).param("rid", e.resourceId()).param("ref", e.cityRef())
                .param("correlation", row.correlationId()).param("result", e.type().denied() ? "DENIED" : "SUCCESS")
                .param("reason", e.reasonCode()).param("severity", e.type().severity()).param("dedupe", row.dedupeKey()).update();
    }

    private JdbcClient.StatementSpec filtered(String sql, Filter f) {
        return db.sql(sql).param("type", f.type()).param("severity", f.severity()).param("result", f.result())
                .param("actor", f.actor()).param("rtype", f.resourceType()).param("rid", f.resourceId())
                .param("city", f.cityId()).param("from", f.from()).param("to", f.to());
    }

    public long count(Filter f) {
        return filtered("SELECT count(*) FROM security_event e " + WHERE, f).query(Long.class).single();
    }

    /** {@code bySeverity} and {@code ascending} come from a closed set, never from request text. */
    public List<EventView> page(Filter f, boolean bySeverity, boolean ascending, int limit, int offset) {
        String direction = ascending ? " ASC" : " DESC";
        String order = bySeverity
                ? "array_position(ARRAY['INFO','LOW','MEDIUM','HIGH'], e.severity)" + direction + ", e.occurred_at DESC, e.id DESC"
                : "e.occurred_at" + direction + ", e.id" + direction;
        return filtered("SELECT e.*, c.slug AS city FROM security_event e LEFT JOIN city c ON c.id = e.city_id " + WHERE
                        + " ORDER BY " + order + " LIMIT :n OFFSET :o", f).param("n", limit).param("o", offset)
                .query((rs, i) -> new EventView(rs.getLong("id"), rs.getString("type"),
                        WireTime.iso(rs.getObject("occurred_at", OffsetDateTime.class)), rs.getString("actor_subject"),
                        rs.getString("actor_role"), rs.getString("action"), rs.getString("resource_type"),
                        rs.getString("resource_id"), rs.getObject("city_id", UUID.class), rs.getString("city"),
                        rs.getString("correlation_id"), rs.getString("result"), rs.getString("reason_code"),
                        rs.getString("severity"))).list();
    }

    public List<Count> countBy(String column, OffsetDateTime from) {
        String key = "severity".equals(column) ? "severity" : "type";
        return db.sql("SELECT " + key + " AS k, count(*) AS n FROM security_event WHERE occurred_at >= :from GROUP BY 1 ORDER BY n DESC, k")
                .param("from", from).query((rs, i) -> new Count(rs.getString("k"), rs.getLong("n"))).list();
    }

    public List<CityCount> countByCity(OffsetDateTime from) {
        return db.sql("""
                SELECT e.city_id, c.slug, count(*) AS n FROM security_event e LEFT JOIN city c ON c.id = e.city_id
                WHERE e.occurred_at >= :from GROUP BY 1, 2 ORDER BY n DESC, c.slug NULLS LAST""")
                .param("from", from)
                .query((rs, i) -> new CityCount(rs.getObject("city_id", UUID.class), rs.getString("slug"), rs.getLong("n"))).list();
    }

    /** One row per calendar day of the business time zone, days without events included. */
    public List<DayCount> series(java.time.LocalDate first, java.time.LocalDate last) {
        return db.sql("""
                SELECT to_char(d.day, 'YYYY-MM-DD') AS day, count(e.id) AS n
                FROM generate_series(CAST(:first AS timestamp), CAST(:last AS timestamp), interval '1 day') AS d(day)
                LEFT JOIN security_event e
                  ON e.occurred_at >= d.day AT TIME ZONE :zone AND e.occurred_at < (d.day + interval '1 day') AT TIME ZONE :zone
                GROUP BY d.day ORDER BY d.day""")
                .param("first", first.toString()).param("last", last.toString()).param("zone", WireTime.ZONE.getId())
                .query((rs, i) -> new DayCount(rs.getString("day"), rs.getLong("n"))).list();
    }
}
