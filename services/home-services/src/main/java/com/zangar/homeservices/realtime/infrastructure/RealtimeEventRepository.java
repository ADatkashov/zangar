package com.zangar.homeservices.realtime.infrastructure;

import com.zangar.homeservices.realtime.domain.RealtimeEvent;
import com.zangar.homeservices.realtime.domain.Viewer;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.Duration;
import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class RealtimeEventRepository {
    private static final UUID NOBODY = new UUID(0, 0);
    private static final String SELECT = """
            SELECT id, tx::text AS tx, topic, action, booking_id, target_id, client_subject, partner_id, specialist_id,
                   former_specialist_id, direct_subject, direct_apps, control_permission, created_at
            FROM realtime_event WHERE tx >= CAST(:from AS xid8)
            AND tx < pg_snapshot_xmax(pg_current_snapshot())""";

    private final JdbcClient jdbc;

    RealtimeEventRepository(JdbcClient jdbc) { this.jdbc = jdbc; }

    /** Oldest transaction still running. Taken BEFORE a read, it is a cursor that cannot skip a late commit. */
    public long horizon() {
        return Long.parseLong(jdbc.sql("SELECT pg_snapshot_xmin(pg_current_snapshot())::text").query(String.class).single());
    }

    public List<RealtimeEvent> since(long from, int limit) {
        return jdbc.sql(SELECT + " ORDER BY id LIMIT :limit").param("from", Long.toString(from)).param("limit", limit)
                .query(RealtimeEventRepository::map).list();
    }

    /** Coarse prefilter by the viewer's keys; {@link Viewer#sees} stays the authority. */
    public List<RealtimeEvent> sinceFor(Viewer v, long from, int limit) {
        return jdbc.sql(SELECT + """
                 AND (client_subject = :subject OR direct_subject = :subject OR partner_id = :partner
                      OR specialist_id = :specialist OR former_specialist_id = :specialist
                      OR (:control AND control_permission IS NOT NULL))
                ORDER BY id LIMIT :limit""")
                .param("from", Long.toString(from)).param("subject", v.subject())
                .param("partner", v.partnerId() == null ? NOBODY : v.partnerId())
                .param("specialist", v.specialistId() == null ? NOBODY : v.specialistId())
                .param("control", v.app() == com.zangar.homeservices.realtime.domain.ClientApp.CONTROL)
                .param("limit", limit).query(RealtimeEventRepository::map).list();
    }

    public int purgeOlderThan(Duration age) {
        return jdbc.sql("DELETE FROM realtime_event WHERE created_at < clock_timestamp() - make_interval(secs => :seconds) AND city_open(city_id)")
                .param("seconds", (double) age.toSeconds()).update();
    }

    private static RealtimeEvent map(ResultSet rs, int row) throws SQLException {
        var routing = new RealtimeEvent.Routing(rs.getString("client_subject"), rs.getObject("partner_id", UUID.class),
                rs.getObject("specialist_id", UUID.class), rs.getObject("former_specialist_id", UUID.class),
                rs.getString("direct_subject"), rs.getString("direct_apps"), rs.getString("control_permission"));
        return new RealtimeEvent(rs.getLong("id"), Long.parseLong(rs.getString("tx")), rs.getString("topic"),
                rs.getString("action"), rs.getObject("booking_id", UUID.class), rs.getObject("target_id", UUID.class),
                routing, rs.getObject("created_at", OffsetDateTime.class).toInstant());
    }
}
