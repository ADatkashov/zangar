package com.zangar.aitower.monitoring.infrastructure;

import static com.zangar.aitower.shared.Db.ts;

import com.zangar.aitower.monitoring.domain.Observation;
import java.time.Instant;
import java.util.List;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
public class ObservationRepository {
    private final JdbcClient jdbc;

    ObservationRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** A source reports its whole current picture of one kind; what it no longer reports is removed. */
    public void replace(String source, String kind, List<Observation> items, Instant now) {
        jdbc.sql("DELETE FROM observation WHERE source = ? AND kind = ?").params(source, kind).update();
        for (Observation o : items) {
            jdbc.sql("""
                    INSERT INTO observation (subject, source, kind, ref, state, summary, observed_at, received_at)
                    VALUES (?, ?, ?, ?, ?, ?, ?, ?) ON CONFLICT DO NOTHING
                    """).params(o.subject(), source, kind, o.ref(), o.state(), o.summary(), ts(o.observedAt()), ts(now)).update();
        }
    }

    public List<Observation> list() {
        return jdbc.sql("SELECT * FROM observation ORDER BY kind, observed_at DESC LIMIT 1000").query(Observation.class).list();
    }
}
