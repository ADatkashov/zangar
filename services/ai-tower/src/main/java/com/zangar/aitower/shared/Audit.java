package com.zangar.aitower.shared;

import java.time.Clock;
import java.time.Instant;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Append-only journal; the database refuses updates and deletes. Never pass secrets or session content. */
@Component
public class Audit {
    public record Entry(long id, Instant at, String actor, String action, String target, String detail) {}

    private final JdbcClient jdbc;
    private final Clock clock;

    Audit(JdbcClient jdbc, Clock clock) {
        this.jdbc = jdbc;
        this.clock = clock;
    }

    public void record(String actor, String action, Object target, String detail) {
        jdbc.sql("INSERT INTO audit_log (at, actor, action, target, detail) VALUES (?, ?, ?, ?, ?)")
                .params(Db.ts(clock.instant()), actor, action, String.valueOf(target), detail == null ? "" : detail)
                .update();
    }

    public List<Entry> latest(int limit) {
        return jdbc.sql("SELECT * FROM audit_log ORDER BY id DESC LIMIT ?").param(Math.clamp(limit, 1, 500))
                .query((rs, i) -> new Entry(rs.getLong("id"), Db.instant(rs, "at"), rs.getString("actor"),
                        rs.getString("action"), rs.getString("target"), rs.getString("detail")))
                .list();
    }
}
