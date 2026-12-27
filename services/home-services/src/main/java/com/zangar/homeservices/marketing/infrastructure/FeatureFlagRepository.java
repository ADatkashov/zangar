package com.zangar.homeservices.marketing.infrastructure;

import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.domain.MarketingFeatures.Flag;

@Repository
public class FeatureFlagRepository {
    private final JdbcClient jdbc;

    FeatureFlagRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<Boolean> enabled(String key) {
        return jdbc.sql("SELECT enabled FROM mkt_feature_flag WHERE flag_key = :k").param("k", key)
                .query(Boolean.class).optional();
    }

    public List<Flag> list() {
        return jdbc.sql("SELECT flag_key, enabled, updated_at FROM mkt_feature_flag ORDER BY flag_key")
                .query((rs, n) -> new Flag(rs.getString(1), rs.getBoolean(2), rs.getObject(3, java.time.OffsetDateTime.class).toString()))
                .list();
    }

    public void upsert(String key, boolean enabled, String actor) {
        jdbc.sql("""
                INSERT INTO mkt_feature_flag (flag_key, enabled, updated_by) VALUES (:k, :e, :a)
                ON CONFLICT (flag_key) DO UPDATE SET enabled = :e, updated_by = :a, updated_at = current_timestamp
                """).param("k", key).param("e", enabled).param("a", actor).update();
    }
}
