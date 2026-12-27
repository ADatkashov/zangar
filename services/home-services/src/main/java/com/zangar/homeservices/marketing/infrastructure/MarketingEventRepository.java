package com.zangar.homeservices.marketing.infrastructure;

import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

/** The marketing event log (mkt_event). */
@Repository
public class MarketingEventRepository {
    private final JdbcClient jdbc;

    MarketingEventRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    /** Returns false for a duplicate (name, dedupe key). */
    public boolean insert(String name, int version, String dedupeKey, String subjectHash, String service, String city, UUID campaignId,
                          String propsJson) {
        return jdbc.sql("""
                INSERT INTO mkt_event (name, schema_version, dedupe_key, subject_hash, service, city, campaign_id, props)
                VALUES (:n, :v, :d, :s, :svc, :city, :c, CAST(:p AS jsonb))
                ON CONFLICT (name, dedupe_key) DO NOTHING
                """).param("n", name).param("v", version).param("d", dedupeKey)
                .param("s", subjectHash).param("svc", service).param("city", city)
                .param("c", campaignId).param("p", propsJson).update() == 1;
    }

    public long recentCount(String name, String subjectHash, int minutes) {
        return jdbc.sql("SELECT count(*) FROM mkt_event WHERE name = :n AND subject_hash = :s AND occurred_at > current_timestamp - make_interval(mins => :m)")
                .param("n", name).param("s", subjectHash).param("m", minutes).query(Long.class).single();
    }
}
