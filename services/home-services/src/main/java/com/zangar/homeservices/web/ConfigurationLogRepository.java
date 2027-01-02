package com.zangar.homeservices.web;

import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Read side of control_configuration_event, the history of Control changes written by {@link ControlAudit}. */
@Repository
public class ConfigurationLogRepository {
    public record Entry(long id, String actorSubject, String action, String resourceId, String createdAt) {}

    /** Null fields do not filter. */
    public record Filter(String actor, String action, String resourceId, OffsetDateTime from, OffsetDateTime to) {}

    private static final String WHERE = """
             WHERE (CAST(:actor AS text) IS NULL OR actor_subject = :actor) AND (CAST(:action AS text) IS NULL OR action = :action)
               AND (CAST(:resource AS text) IS NULL OR resource_id = :resource)
               AND (CAST(:from AS timestamptz) IS NULL OR created_at >= :from) AND (CAST(:to AS timestamptz) IS NULL OR created_at < :to)""";

    private final JdbcClient db;

    ConfigurationLogRepository(JdbcClient db) {
        this.db = db;
    }

    public long count(Filter f) {
        return bind(db.sql("SELECT count(*) FROM control_configuration_event " + WHERE), f).query(Long.class).single();
    }

    public List<Entry> page(Filter f, int limit, int offset) {
        return bind(db.sql("SELECT id, actor_subject, action, resource_id, created_at FROM control_configuration_event "
                + WHERE + " ORDER BY id DESC LIMIT :n OFFSET :o"), f).param("n", limit).param("o", offset)
                .query((rs, i) -> new Entry(rs.getLong("id"), rs.getString("actor_subject"), rs.getString("action"),
                        rs.getString("resource_id"),
                        rs.getObject("created_at", OffsetDateTime.class).withOffsetSameInstant(ZoneOffset.UTC).toString()))
                .list();
    }

    private static JdbcClient.StatementSpec bind(JdbcClient.StatementSpec sql, Filter f) {
        return sql.param("actor", f.actor()).param("action", f.action()).param("resource", f.resourceId())
                .param("from", f.from()).param("to", f.to());
    }
}
