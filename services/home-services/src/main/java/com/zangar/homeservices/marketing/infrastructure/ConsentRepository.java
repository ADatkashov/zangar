package com.zangar.homeservices.marketing.infrastructure;

import com.zangar.homeservices.shared.GlobalSwitches;
import java.util.List;
import java.util.Optional;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.ConsentModels.ChannelStats;
import com.zangar.homeservices.marketing.application.ConsentModels.DeliveryPref;
import com.zangar.homeservices.marketing.domain.Audience;
import com.zangar.homeservices.marketing.domain.QuietHours;

/**
 * Marketing consent, its hashed history and delivery preferences, per audience. Customers (CLIENT) keep their original
 * tables; specialists and business users have their own, so one audience's row can never answer for another.
 */
@Repository
public class ConsentRepository {
    private final JdbcClient jdbc;

    private final GlobalSwitches switches;

    ConsentRepository(JdbcClient jdbc, GlobalSwitches switches) {
        this.jdbc = jdbc;
        this.switches = switches;
    }

    public Optional<DeliveryPref> deliveryPref(Audience audience, String subject) {
        String sql = audience == Audience.CLIENT
                ? "SELECT quiet_start_minute, quiet_end_minute, max_per_week FROM mkt_delivery_pref WHERE subject = :s"
                : "SELECT quiet_start_minute, quiet_end_minute, max_per_week FROM mkt_audience_delivery_pref WHERE subject = :s AND audience = :a";
        return jdbc.sql(sql).param("s", subject).param("a", audience.name())
                .query((rs, n) -> new DeliveryPref(rs.getInt(1), rs.getInt(2), rs.getInt(3))).optional();
    }

    public void saveDeliveryPref(Audience audience, String subject, DeliveryPref pref) {
        String sql = audience == Audience.CLIENT ? """
                INSERT INTO mkt_delivery_pref (subject, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, :q, :e, :c)
                ON CONFLICT (subject) DO UPDATE SET quiet_start_minute = :q, quiet_end_minute = :e, max_per_week = :c, updated_at = current_timestamp
                """ : """
                INSERT INTO mkt_audience_delivery_pref (subject, audience, quiet_start_minute, quiet_end_minute, max_per_week) VALUES (:s, :a, :q, :e, :c)
                ON CONFLICT (subject, audience) DO UPDATE SET quiet_start_minute = :q, quiet_end_minute = :e, max_per_week = :c, updated_at = current_timestamp
                """;
        jdbc.sql(sql).param("s", subject).param("a", audience.name()).param("q", pref.quietStartMinute()).param("e", pref.quietEndMinute())
                .param("c", pref.maxPerWeek()).update();
    }

    public List<ChannelStats> stats(Audience audience) {
        String sql = audience == Audience.CLIENT ? """
                SELECT c.channel, count(*) FILTER (WHERE k.granted), count(*) FILTER (WHERE NOT k.granted)
                FROM (VALUES ('push'), ('sms'), ('email')) c(channel) LEFT JOIN mkt_consent k ON k.channel = c.channel
                GROUP BY c.channel ORDER BY c.channel""" : """
                SELECT c.channel, count(*) FILTER (WHERE k.granted), count(*) FILTER (WHERE NOT k.granted)
                FROM (VALUES ('push')) c(channel) LEFT JOIN mkt_audience_consent k ON k.channel = c.channel AND k.audience = :a
                GROUP BY c.channel ORDER BY c.channel""";
        return jdbc.sql(sql).param("a", audience.name())
                .query((rs, n) -> new ChannelStats(rs.getString(1), rs.getLong(2), rs.getLong(3))).list();
    }

    /** The person's consent for the audience in force: the stored one, unless the platform published a withdrawal. */
    public boolean granted(Audience audience, String subject, String channel) {
        return allowed(audience, subject, channel, "");
    }

    /** May a message be sent now: the consent, and no pending deletion. */
    public boolean sendable(Audience audience, String subject, String channel) {
        return allowed(audience, subject, channel, switches.marketingHold("subject"));
    }

    private boolean allowed(Audience audience, String subject, String channel, String also) {
        String from = audience == Audience.CLIENT ? " FROM mkt_consent WHERE subject = :s AND channel = :c"
                : " FROM mkt_audience_consent WHERE subject = :s AND audience = :a AND channel = :c";
        return jdbc.sql("SELECT granted AND home_consent_allowed(subject, :a, channel)" + also + from)
                .param("s", subject).param("a", audience.name()).param("c", channel)
                .query(Boolean.class).optional().orElse(false);
    }

    public int weeklyCap(Audience audience, String subject) {
        return jdbc.sql("SELECT home_marketing_cap(:s, :a)").param("s", subject).param("a", audience.name())
                .query(Integer.class).single();
    }

    /** The quiet window the platform published for the audience, if any. */
    public Optional<QuietHours.Window> publishedQuiet(Audience audience, String subject) {
        return jdbc.sql("SELECT start_minute, end_minute FROM home_marketing_quiet(:s, :a)").param("s", subject)
                .param("a", audience.name())
                .query((rs, n) -> new QuietHours.Window(rs.getInt(1), rs.getInt(2))).optional();
    }

    /** The person allowed it again here, as this audience. */
    public void lift(Audience audience, String subject, String kind, String name) {
        jdbc.sql("SELECT home_restriction_lift(:s, :k, :a, :n)").param("s", subject).param("k", kind)
                .param("a", audience.name()).param("n", name).query(rs -> { });
    }

    public void save(Audience audience, String subject, String channel, boolean granted) {
        String sql = audience == Audience.CLIENT ? """
                INSERT INTO mkt_consent (subject, channel, granted) VALUES (:s, :c, :g)
                ON CONFLICT (subject, channel) DO UPDATE SET granted = :g, updated_at = current_timestamp
                """ : """
                INSERT INTO mkt_audience_consent (subject, audience, channel, granted) VALUES (:s, :a, :c, :g)
                ON CONFLICT (subject, audience, channel) DO UPDATE SET granted = :g, updated_at = current_timestamp
                """;
        jdbc.sql(sql).param("s", subject).param("a", audience.name()).param("c", channel).param("g", granted).update();
    }

    public void addHistory(Audience audience, String subjectHash, String channel, boolean granted, String source) {
        jdbc.sql("INSERT INTO mkt_consent_event (subject_hash, audience, channel, granted, source) VALUES (:h, :a, :c, :g, :src)")
                .param("h", subjectHash).param("a", audience.name()).param("c", channel).param("g", granted).param("src", source).update();
    }
}
