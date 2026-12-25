package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.web.ApiException;
import java.util.List;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

/**
 * Marketing consent is opt-in: no row means NOT granted. Every change is written to an append-only history (subject hashed),
 * and delivery preferences (quiet hours, weekly cap) are the customer's own. Always available: it is never behind a feature flag.
 */
@Service
public class ConsentService {
    public record Consent(boolean push, boolean sms, boolean email, int quietStartMinute, int quietEndMinute, int maxPerWeek) {}

    /** Null fields are left unchanged. */
    public record Update(Boolean push, Boolean sms, Boolean email, Integer quietStartMinute, Integer quietEndMinute, Integer maxPerWeek) {}

    public record ChannelStats(String channel, long granted, long withdrawn) {}

    private final JdbcClient jdbc;
    private final MarketingEventService events;

    ConsentService(JdbcClient jdbc, MarketingEventService events) {
        this.jdbc = jdbc;
        this.events = events;
    }

    public Consent get(String subject) {
        boolean push = granted(subject, "push");
        boolean sms = granted(subject, "sms");
        boolean email = granted(subject, "email");
        int[] pref = jdbc.sql("SELECT quiet_start_minute, quiet_end_minute, max_per_week FROM mkt_delivery_pref WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new int[] {rs.getInt(1), rs.getInt(2), rs.getInt(3)}).optional().orElse(new int[] {1260, 540, 3});
        return new Consent(push, sms, email, pref[0], pref[1], pref[2]);
    }

    @Transactional
    public Consent update(String subject, Update u, String source) {
        if (u.push() == null && u.sms() == null && u.email() == null && u.quietStartMinute() == null
                && u.quietEndMinute() == null && u.maxPerWeek() == null) {
            throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Nothing to update");
        }
        set(subject, "push", u.push(), source);
        set(subject, "sms", u.sms(), source);
        set(subject, "email", u.email(), source);
        if (u.quietStartMinute() != null || u.quietEndMinute() != null || u.maxPerWeek() != null) {
            Consent cur = get(subject);
            int start = u.quietStartMinute() == null ? cur.quietStartMinute() : u.quietStartMinute();
            int end = u.quietEndMinute() == null ? cur.quietEndMinute() : u.quietEndMinute();
            int cap = u.maxPerWeek() == null ? cur.maxPerWeek() : u.maxPerWeek();
            if (start < 0 || start > 1439 || end < 0 || end > 1439 || cap < 0 || cap > 7) {
                throw new ApiException(HttpStatus.BAD_REQUEST, "validation_failed", "Invalid delivery preferences");
            }
            jdbc.sql("""
                    INSERT INTO mkt_delivery_pref (subject, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, :a, :b, :c)
                    ON CONFLICT (subject) DO UPDATE SET quiet_start_minute = :a, quiet_end_minute = :b, max_per_week = :c, updated_at = current_timestamp
                    """).param("s", subject).param("a", start).param("b", end).param("c", cap).update();
        }
        return get(subject);
    }

    /** Aggregates only. */
    public List<ChannelStats> stats() {
        return jdbc.sql("""
                SELECT c.channel, count(*) FILTER (WHERE k.granted), count(*) FILTER (WHERE NOT k.granted)
                FROM (VALUES ('push'), ('sms'), ('email')) c(channel) LEFT JOIN mkt_consent k ON k.channel = c.channel
                GROUP BY c.channel ORDER BY c.channel""")
                .query((rs, n) -> new ChannelStats(rs.getString(1), rs.getLong(2), rs.getLong(3))).list();
    }

    /** True when the customer may be contacted on the channel right now (consent only; quiet hours and caps are applied by the sender). */
    public boolean granted(String subject, String channel) {
        return jdbc.sql("SELECT granted FROM mkt_consent WHERE subject = :s AND channel = :c").param("s", subject).param("c", channel)
                .query(Boolean.class).optional().orElse(false);
    }

    private void set(String subject, String channel, Boolean value, String source) {
        if (value == null) return;
        boolean before = granted(subject, channel);
        jdbc.sql("""
                INSERT INTO mkt_consent (subject, channel, granted) VALUES (:s, :c, :g)
                ON CONFLICT (subject, channel) DO UPDATE SET granted = :g, updated_at = current_timestamp
                """).param("s", subject).param("c", channel).param("g", value).update();
        if (before != value) {
            jdbc.sql("INSERT INTO mkt_consent_event (subject_hash, channel, granted, source) VALUES (:h, :c, :g, :src)")
                    .param("h", events.hash(subject)).param("c", channel).param("g", value).param("src", source).update();
        }
    }
}
