package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.shared.GlobalSwitches;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.ConsentModels.ChannelStats;
import com.zangar.homeservices.marketing.application.ConsentModels.DeliveryPref;
import com.zangar.homeservices.marketing.domain.QuietHours;

/** Marketing consent, its hashed history and delivery preferences. */
@Repository
public class ConsentRepository {
    private final JdbcClient jdbc;

    private final GlobalSwitches switches;

    ConsentRepository(JdbcClient jdbc, GlobalSwitches switches) {
        this.jdbc = jdbc;
        this.switches = switches;
    }

    public Optional<DeliveryPref> deliveryPref(String subject) {
        return jdbc.sql("SELECT quiet_start_minute, quiet_end_minute, max_per_week FROM mkt_delivery_pref WHERE subject = :s").param("s", subject)
                .query((rs, n) -> new DeliveryPref(rs.getInt(1), rs.getInt(2), rs.getInt(3))).optional();
    }

    public void saveDeliveryPref(String subject, int start, int end, int cap) {
        jdbc.sql("""
                INSERT INTO mkt_delivery_pref (subject, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, :a, :b, :c)
                ON CONFLICT (subject) DO UPDATE SET quiet_start_minute = :a, quiet_end_minute = :b, max_per_week = :c, updated_at = current_timestamp
                """).param("s", subject).param("a", start).param("b", end).param("c", cap).update();
    }

    public List<ChannelStats> stats() {
        return jdbc.sql("""
                SELECT c.channel, count(*) FILTER (WHERE k.granted), count(*) FILTER (WHERE NOT k.granted)
                FROM (VALUES ('push'), ('sms'), ('email')) c(channel) LEFT JOIN mkt_consent k ON k.channel = c.channel
                GROUP BY c.channel ORDER BY c.channel""")
                .query((rs, n) -> new ChannelStats(rs.getString(1), rs.getLong(2), rs.getLong(3))).list();
    }

    /** The person's consent in force: the stored one, unless the platform published a withdrawal. */
    public boolean granted(String subject, String channel) {
        return jdbc.sql("SELECT granted AND home_consent_allowed(subject, channel) FROM mkt_consent "
                        + "WHERE subject = :s AND channel = :c").param("s", subject).param("c", channel)
                .query(Boolean.class).optional().orElse(false);
    }

    /** May a message be sent now: the consent, and no pending deletion. */
    public boolean sendable(String subject, String channel) {
        return jdbc.sql("SELECT granted AND home_consent_allowed(subject, channel)" + switches.marketingHold("subject")
                        + " FROM mkt_consent WHERE subject = :s AND channel = :c").param("s", subject).param("c", channel)
                .query(Boolean.class).optional().orElse(false);
    }

    public int weeklyCap(String subject) {
        return jdbc.sql("SELECT home_marketing_cap(:s)").param("s", subject).query(Integer.class).single();
    }

    /** The quiet window the platform published, if any. */
    public Optional<QuietHours.Window> publishedQuiet(String subject) {
        return jdbc.sql("SELECT start_minute, end_minute FROM home_marketing_quiet(:s)").param("s", subject)
                .query((rs, n) -> new QuietHours.Window(rs.getInt(1), rs.getInt(2))).optional();
    }

    /** The person allowed it again here. */
    public void lift(String subject, String kind, String name) {
        jdbc.sql("SELECT home_restriction_lift(:s, :k, 'CLIENT', :n)").param("s", subject).param("k", kind)
                .param("n", name).query(rs -> { });
    }

    public void save(String subject, String channel, boolean granted) {
        jdbc.sql("""
                INSERT INTO mkt_consent (subject, channel, granted) VALUES (:s, :c, :g)
                ON CONFLICT (subject, channel) DO UPDATE SET granted = :g, updated_at = current_timestamp
                """).param("s", subject).param("c", channel).param("g", granted).update();
    }

    public void addHistory(String subjectHash, String channel, boolean granted, String source) {
        jdbc.sql("INSERT INTO mkt_consent_event (subject_hash, channel, granted, source) VALUES (:h, :c, :g, :src)")
                .param("h", subjectHash).param("c", channel).param("g", granted).param("src", source).update();
    }
}
