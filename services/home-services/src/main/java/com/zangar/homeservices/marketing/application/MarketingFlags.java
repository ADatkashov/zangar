package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import java.util.Set;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Component;

/** Backend feature flags of the marketing domain (table mkt_feature_flag). A missing or false row means OFF (fail closed). */
@Component
public class MarketingFlags {
    public static final Set<String> KNOWN = Set.of("marketing.campaigns", "marketing.promo_codes", "marketing.referrals",
            "marketing.push", "marketing.ads_paid", "marketing.external_providers", "marketing.ai");

    public record Flag(String key, boolean enabled, String updatedAt) {}

    private final JdbcClient jdbc;

    MarketingFlags(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public boolean enabled(String key) {
        return jdbc.sql("SELECT enabled FROM mkt_feature_flag WHERE flag_key = :k").param("k", key)
                .query(Boolean.class).optional().orElse(false);
    }

    /** Throws 404 (the feature does not exist for the caller) when the flag is off. */
    public void require(String key) {
        if (!enabled(key)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "feature_disabled", "This feature is not enabled");
        }
    }

    public List<Flag> list() {
        return jdbc.sql("SELECT flag_key, enabled, updated_at FROM mkt_feature_flag ORDER BY flag_key")
                .query((rs, n) -> new Flag(rs.getString(1), rs.getBoolean(2), rs.getObject(3, java.time.OffsetDateTime.class).toString()))
                .list();
    }

    public Flag set(String key, boolean enabled, String actor) {
        if (!KNOWN.contains(key)) {
            throw new ApiException(HttpStatus.NOT_FOUND, "flag_not_found", "Unknown flag");
        }
        jdbc.sql("""
                INSERT INTO mkt_feature_flag (flag_key, enabled, updated_by) VALUES (:k, :e, :a)
                ON CONFLICT (flag_key) DO UPDATE SET enabled = :e, updated_by = :a, updated_at = current_timestamp
                """).param("k", key).param("e", enabled).param("a", actor).update();
        return list().stream().filter(f -> f.key().equals(key)).findFirst().orElseThrow();
    }
}
