package com.zangar.homeservices.marketing.infrastructure;

import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;
import com.zangar.homeservices.marketing.application.PushModels.Device;
import com.zangar.homeservices.marketing.domain.Audience;

/** Push sends (at-most-once per person and campaign) and the devices they go to: the audience's own application only. */
@Repository
public class PushRepository {
    /** The stored campaign fields a dispatch is checked against. */
    public record PushCampaign(String channel, String status, String approval, String audience, String creative, String link,
                               OffsetDateTime start, OffsetDateTime end) {}

    private final JdbcClient jdbc;

    PushRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    public Optional<PushCampaign> findCampaign(UUID campaignId) {
        return jdbc.sql("SELECT channel, status, approval_status, audience::text, creative::text, landing_deep_link, starts_at, ends_at FROM mkt_campaign WHERE id = :id")
                .param("id", campaignId).query((rs, n) -> new PushCampaign(rs.getString(1), rs.getString(2), rs.getString(3), rs.getString(4),
                        rs.getString(5), rs.getString(6), rs.getObject(7, OffsetDateTime.class), rs.getObject(8, OffsetDateTime.class)))
                .optional();
    }

    public boolean alreadyClaimed(UUID campaignId, String subject) {
        return jdbc.sql("SELECT 1 FROM mkt_push_send WHERE campaign_id = :c AND subject = :s").param("c", campaignId).param("s", subject)
                .query(Integer.class).optional().isPresent();
    }

    /** The weekly cap is counted per audience. */
    public long sentSince(Audience audience, String subject, OffsetDateTime since) {
        return jdbc.sql("SELECT count(*) FROM mkt_push_send WHERE subject = :s AND audience = :a AND status = 'sent' AND created_at > :since")
                .param("s", subject).param("a", audience.name()).param("since", since).query(Long.class).single();
    }

    /** Returns 0 on a unique conflict: another dispatch got there first. */
    public int claim(UUID campaignId, Audience audience, String subject) {
        return jdbc.sql("INSERT INTO mkt_push_send (campaign_id, audience, subject) VALUES (:c, :a, :s) ON CONFLICT DO NOTHING")
                .param("c", campaignId).param("a", audience.name()).param("s", subject).update();
    }

    public boolean failedExists(UUID campaignId, String subject) {
        return jdbc.sql("SELECT 1 FROM mkt_push_send WHERE campaign_id = :c AND subject = :s AND status = 'failed'").param("c", campaignId)
                .param("s", subject).query(Integer.class).optional().isPresent();
    }

    /** Takes over a send no device accepted, for a retry. Returns 0 when another worker did it first. */
    public int reclaimFailed(UUID campaignId, String subject) {
        return jdbc.sql("UPDATE mkt_push_send SET status = 'queued', updated_at = current_timestamp WHERE campaign_id = :c AND subject = :s AND status = 'failed'")
                .param("c", campaignId).param("s", subject).update();
    }

    public List<Device> devices(Audience audience, String subject) {
        return jdbc.sql("SELECT id, token, locale FROM notification_device WHERE subject = :s AND app = :app")
                .param("s", subject).param("app", audience.app()).query((rs, n) -> new Device(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3))).list();
    }

    /** The person has not switched push off altogether in the audience's application, here or on the platform. */
    public boolean pushEnabled(Audience audience, String subject) {
        return jdbc.sql("SELECT coalesce((SELECT push_enabled FROM notification_preference WHERE subject = :s AND app = :app), true)"
                        + " AND home_notification_allowed(:s, :app, 'push')")
                .param("s", subject).param("app", audience.app()).query(Boolean.class).single();
    }

    public void deleteDevice(UUID id, String token) {
        jdbc.sql("DELETE FROM notification_device WHERE id = :id AND token = :t AND NOT home_is_read_copy()").param("id", id).param("t", token).update();
    }

    /** True on a shard that only holds copies of company data: campaigns are run from the primary. */
    public boolean onReadCopy() {
        return jdbc.sql("SELECT home_is_read_copy()").query(Boolean.class).single();
    }

    public void finish(UUID campaignId, String subject, String status, int devicesSent) {
        jdbc.sql("UPDATE mkt_push_send SET status = :st, devices_sent = :n, updated_at = current_timestamp WHERE campaign_id = :c AND subject = :s")
                .param("st", status).param("n", devicesSent).param("c", campaignId).param("s", subject).update();
    }

    public Map<String, Long> countsByStatus(UUID campaignId) {
        Map<String, Long> by = new HashMap<>();
        jdbc.sql("SELECT status, count(*) FROM mkt_push_send WHERE campaign_id = :c GROUP BY status").param("c", campaignId)
                .query((rs, n) -> by.put(rs.getString(1), rs.getLong(2))).list();
        return by;
    }
}
