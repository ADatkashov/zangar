package com.zangar.featureflags.flags.infrastructure;

import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.featureflags.flags.domain.FlagView;

@Repository
public class FeatureFlagRepository {
    private final JdbcClient jdbc;

    FeatureFlagRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<Boolean> enabled(String key) {
        return jdbc.sql("SELECT enabled FROM feature_flag WHERE flag_key = :k").param("k", key)
                .query(Boolean.class).optional();
    }

    public List<FlagView> list() {
        return jdbc.sql("SELECT flag_key, enabled, updated_at, updated_by FROM feature_flag ORDER BY flag_key")
                .query((rs, n) -> new FlagView(rs.getString(1), rs.getBoolean(2),
                        rs.getObject(3, java.time.OffsetDateTime.class).toString(), rs.getString(4)))
                .list();
    }

    public FlagView upsert(String key, boolean enabled, String actor) {
        return jdbc.sql("""
                INSERT INTO feature_flag (flag_key, enabled, updated_by) VALUES (:k, :e, :a)
                ON CONFLICT (flag_key) DO UPDATE SET enabled = :e, updated_by = :a, updated_at = current_timestamp
                RETURNING flag_key, enabled, updated_at, updated_by
                """).param("k", key).param("e", enabled).param("a", actor)
                .query((rs, n) -> new FlagView(rs.getString(1), rs.getBoolean(2),
                        rs.getObject(3, java.time.OffsetDateTime.class).toString(), rs.getString(4)))
                .single();
    }

    public void insertAudit(String key, boolean enabled, Boolean previousEnabled, String actorSubject) {
        jdbc.sql("""
                INSERT INTO feature_flag_audit (flag_key, enabled, previous_enabled, actor_subject)
                VALUES (:k, :e, :p, :a)
                """).param("k", key).param("e", enabled).param("p", previousEnabled).param("a", actorSubject)
                .update();
    }
}
