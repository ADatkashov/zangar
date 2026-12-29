package com.zangar.beauty.realtime.infrastructure;

import com.zangar.beauty.shared.Shards;
import com.zangar.beauty.realtime.domain.Audience;
import com.zangar.beauty.realtime.domain.Signal;
import java.time.Instant;
import java.time.OffsetDateTime;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** Appointment events as signals, limited by the same row predicate as the caller's appointment list. */
@Repository
public class SignalRepository {
    private final JdbcClient jdbc;

    private final Shards shards;

    SignalRepository(JdbcClient jdbc, Shards shards) {
        this.shards = shards;
        this.jdbc = jdbc;
    }

    private static String predicate(Audience scope) {
        return switch (scope) {
            case CONSUMER -> "a.consumer_subject = :owner "
                    + "AND NOT coalesce(a.city_id = ANY(CAST(:elsewhere AS uuid[])), false)";
            case PARTNER -> "a.partner_id = :owner";
            case SPECIALIST -> "a.specialist_id = :owner";
        };
    }

    public List<Signal> after(Audience scope, Object owner, long cursor, int limit) {
        var query = jdbc.sql("""
                        SELECT e.id, e.action, e.appointment_id, e.created_at
                        FROM appointment_event e JOIN appointment_request a ON a.id = e.appointment_id
                        WHERE e.id > :cursor AND %s
                        ORDER BY e.id LIMIT :limit
                        """.formatted(predicate(scope)));
        if (scope == Audience.CONSUMER) query = query.param("elsewhere", shards.elsewhere());
        return query
                .param("cursor", cursor)
                .param("owner", owner)
                .param("limit", limit)
                .query((rs, i) -> new Signal(rs.getLong("id"), "appointment", rs.getString("action"),
                        rs.getObject("appointment_id", UUID.class), rs.getObject("created_at", OffsetDateTime.class)))
                .list();
    }

    /**
     * The newest event id that no still-running transaction can precede: ids are taken before commit, so a
     * recent id may be visible while a smaller one is not yet.
     */
    public long settled(Instant before) {
        return jdbc.sql("SELECT coalesce(max(id), 0) FROM appointment_event WHERE created_at < :before")
                .param("before", before.atOffset(ZoneOffset.UTC))
                .query(Long.class)
                .single();
    }
}
