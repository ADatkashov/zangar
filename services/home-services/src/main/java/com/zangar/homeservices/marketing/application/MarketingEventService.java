package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.MarketingEvents;
import com.zangar.homeservices.web.ApiException;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.util.HexFormat;
import java.util.Map;
import java.util.UUID;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.ObjectMapper;

/** Writes catalogued marketing events. Idempotent per (name, dedupe key); subjects are stored only as a salted hash. */
@Service
public class MarketingEventService {
    private final JdbcClient jdbc;
    private final ObjectMapper mapper;
    private final String salt;

    MarketingEventService(JdbcClient jdbc, ObjectMapper mapper, @Value("${zangar.marketing.subject-hash-salt:zangar-dev-salt}") String salt) {
        this.jdbc = jdbc;
        this.mapper = mapper;
        this.salt = salt;
    }

    public String hash(String subject) {
        try {
            byte[] d = MessageDigest.getInstance("SHA-256").digest((salt + ":" + subject).getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(d);
        } catch (java.security.NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** Returns true when the event was stored, false when it was a duplicate. Unknown event names are refused. */
    @Transactional
    public boolean record(String name, String dedupeKey, String subject, String service, String city, UUID campaignId,
                          Map<String, Object> props) {
        MarketingEvents.Definition def = MarketingEvents.find(name);
        if (def == null) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "unknown_event", "Unknown marketing event");
        }
        String json;
        try {
            json = mapper.writeValueAsString(MarketingEvents.sanitize(def, props));
        } catch (RuntimeException e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_props", "Invalid event properties");
        }
        return jdbc.sql("""
                INSERT INTO mkt_event (name, schema_version, dedupe_key, subject_hash, service, city, campaign_id, props)
                VALUES (:n, :v, :d, :s, :svc, :city, :c, CAST(:p AS jsonb))
                ON CONFLICT (name, dedupe_key) DO NOTHING
                """).param("n", name).param("v", def.version()).param("d", dedupeKey)
                .param("s", subject == null ? null : hash(subject)).param("svc", service).param("city", city)
                .param("c", campaignId).param("p", json).update() == 1;
    }

    /** Number of events with this name by this subject in the last {@code minutes}. Used as an abuse limiter. */
    public long recentCount(String name, String subject, int minutes) {
        return jdbc.sql("SELECT count(*) FROM mkt_event WHERE name = :n AND subject_hash = :s AND occurred_at > current_timestamp - make_interval(mins => :m)")
                .param("n", name).param("s", hash(subject)).param("m", minutes).query(Long.class).single();
    }
}
