package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.QuietHours;
import com.zangar.homeservices.notifications.domain.PushContent;
import com.zangar.homeservices.notifications.domain.PushProvider;
import com.zangar.homeservices.web.ApiException;
import java.time.Clock;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.UUID;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Sends an approved, active push campaign to its segment. Safety rules, all enforced here on the server:
 * flag marketing.push, campaign approved and ACTIVE inside its window, recipients only with push consent, quiet hours and the
 * weekly cap respected (deferred, not dropped), at-most-once per person via mkt_push_send, texts only from the approved
 * campaign creative (never generated at send time). Not transactional on purpose: no database transaction spans provider I/O.
 */
@Service
public class MarketingPushService {
    static final String FLAG = "marketing.push";
    static final String CHANNEL = "zangar_marketing";
    static final ZoneId ZONE = ZoneId.of("Asia/Almaty");
    static final int MAX_BATCH = 500;
    static final int TITLE_MAX = 65;
    static final int BODY_MAX = 240;

    public record DispatchResult(int considered, int sent, int failed, int noDevice, int alreadyHandled, int deferredQuietHours, int deferredWeeklyCap) {}

    public record Report(UUID campaignId, long sent, long failed, long noDevice, long queued) {}

    private record Device(UUID id, String token, String locale) {}

    private final JdbcClient jdbc;
    private final MarketingFlags flags;
    private final SegmentService segments;
    private final ObjectProvider<PushProvider> provider;
    private final Clock clock;
    private final ObjectMapper mapper;

    MarketingPushService(JdbcClient jdbc, MarketingFlags flags, SegmentService segments, ObjectProvider<PushProvider> provider, Clock clock, ObjectMapper mapper) {
        this.mapper = mapper;
        this.jdbc = jdbc;
        this.flags = flags;
        this.segments = segments;
        this.provider = provider;
        this.clock = clock;
    }

    public DispatchResult dispatch(UUID campaignId, int batch) {
        flags.require(FLAG);
        PushProvider push = provider.getIfAvailable();
        if (push == null) throw new ApiException(HttpStatus.CONFLICT, "push_provider_unavailable", "Push delivery is not enabled in this environment");
        Map<String, Object> c = jdbc.sql("SELECT channel, status, approval_status, audience::text, creative::text, landing_deep_link, starts_at, ends_at FROM mkt_campaign WHERE id = :id")
                .param("id", campaignId).query((rs, n) -> {
                    Map<String, Object> m = new HashMap<>();
                    m.put("channel", rs.getString(1)); m.put("status", rs.getString(2)); m.put("approval", rs.getString(3));
                    m.put("audience", rs.getString(4)); m.put("creative", rs.getString(5)); m.put("link", rs.getString(6));
                    m.put("start", rs.getObject(7, OffsetDateTime.class)); m.put("end", rs.getObject(8, OffsetDateTime.class));
                    return m;
                }).optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "campaign_not_found", "Campaign not found"));
        if (!"push".equals(c.get("channel"))) throw invalid("Campaign channel is not push");
        if (!"ACTIVE".equals(c.get("status")) || !"approved".equals(c.get("approval"))) throw invalid("Campaign must be approved and ACTIVE");
        OffsetDateTime now = OffsetDateTime.now(clock);
        if (c.get("start") != null && now.isBefore((OffsetDateTime) c.get("start"))) throw invalid("Campaign has not started");
        if (c.get("end") != null && !now.isBefore((OffsetDateTime) c.get("end"))) throw invalid("Campaign has ended");
        JsonNode audience = mapper.readTree((String) c.get("audience"));
        if (!audience.hasNonNull("segmentId")) throw invalid("Campaign audience needs a segmentId");
        UUID segmentId;
        try {
            segmentId = UUID.fromString(audience.get("segmentId").asText());
        } catch (IllegalArgumentException e) {
            throw invalid("Campaign audience segmentId is not valid");
        }
        JsonNode creative = mapper.readTree((String) c.get("creative"));
        for (String locale : List.of("ru", "kk", "en")) {
            Optional<String> t = text(creative, "title", locale);
            Optional<String> b = text(creative, "body", locale);
            if (t.isEmpty() || b.isEmpty()) throw invalid("Creative needs a title and body (a string, or an object by ru/kk/en with ru present)");
            if (t.get().length() > TITLE_MAX || b.get().length() > BODY_MAX) throw invalid("Creative title/body is too long");
        }
        String link = (String) c.get("link");
        int limit = Math.min(Math.max(batch, 1), MAX_BATCH);
        int considered = 0, sent = 0, failed = 0, noDevice = 0, handled = 0, quiet = 0, cap = 0;
        // Recipients already handled for this campaign are excluded in SQL; deferred ones (quiet hours, cap) stay eligible next time.
        for (String subject : segments.pushAudience(segmentId, MAX_BATCH * 10, campaignId)) {
            if (considered >= limit) break;
            if (alreadyClaimed(campaignId, subject)) { handled++; continue; }
            int[] pref = jdbc.sql("SELECT quiet_start_minute, quiet_end_minute, max_per_week FROM mkt_delivery_pref WHERE subject = :s").param("s", subject)
                    .query((rs, n) -> new int[] {rs.getInt(1), rs.getInt(2), rs.getInt(3)}).optional().orElse(new int[] {1260, 540, 3});
            ZonedDateTime local = now.atZoneSameInstant(ZONE);
            if (QuietHours.isQuiet(pref[0], pref[1], local.getHour() * 60 + local.getMinute())) { quiet++; continue; }
            long recent = jdbc.sql("SELECT count(*) FROM mkt_push_send WHERE subject = :s AND status = 'sent' AND created_at > :since")
                    .param("s", subject).param("since", now.minusDays(7)).query(Long.class).single();
            if (recent >= pref[2]) { cap++; continue; }
            // Claim before any I/O: a unique conflict means another dispatch got there first.
            int claimed = jdbc.sql("INSERT INTO mkt_push_send (campaign_id, subject) VALUES (:c, :s) ON CONFLICT DO NOTHING")
                    .param("c", campaignId).param("s", subject).update();
            if (claimed == 0) { handled++; continue; }
            considered++;
            // Re-check consent after the claim so a withdrawal that raced the audience query is honoured.
            boolean consent = jdbc.sql("SELECT granted FROM mkt_consent WHERE subject = :s AND channel = 'push'").param("s", subject)
                    .query(Boolean.class).optional().orElse(false);
            List<Device> devices = consent ? jdbc.sql("SELECT id, token, locale FROM notification_device WHERE subject = :s AND app = 'client'")
                    .param("s", subject).query((rs, n) -> new Device(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3))).list() : List.of();
            int ok = 0;
            for (Device d : devices) {
                PushContent content = new PushContent(text(creative, "title", d.locale()).orElseThrow(), text(creative, "body", d.locale()).orElseThrow(), CHANNEL, false);
                Map<String, String> data = new HashMap<>();
                data.put("app", "client");
                data.put("domain", "marketing");
                data.put("action", "campaign");
                data.put("campaignId", campaignId.toString());
                if (link != null) data.put("link", link);
                PushProvider.Result r = push.send(d.token(), content, data);
                if (r == PushProvider.Result.SENT) ok++;
                if (r == PushProvider.Result.INVALID) {
                    jdbc.sql("DELETE FROM notification_device WHERE id = :id AND token = :t").param("id", d.id()).param("t", d.token()).update();
                }
            }
            String status = devices.isEmpty() ? "no_device" : ok > 0 ? "sent" : "failed";
            jdbc.sql("UPDATE mkt_push_send SET status = :st, devices_sent = :n, updated_at = current_timestamp WHERE campaign_id = :c AND subject = :s")
                    .param("st", status).param("n", ok).param("c", campaignId).param("s", subject).update();
            switch (status) {
                case "sent" -> sent++;
                case "failed" -> failed++;
                default -> noDevice++;
            }
        }
        return new DispatchResult(considered, sent, failed, noDevice, handled, quiet, cap);
    }

    public Report report(UUID campaignId) {
        Map<String, Long> by = new HashMap<>();
        jdbc.sql("SELECT status, count(*) FROM mkt_push_send WHERE campaign_id = :c GROUP BY status").param("c", campaignId)
                .query((rs, n) -> by.put(rs.getString(1), rs.getLong(2))).list();
        return new Report(campaignId, by.getOrDefault("sent", 0L), by.getOrDefault("failed", 0L), by.getOrDefault("no_device", 0L), by.getOrDefault("queued", 0L));
    }

    private boolean alreadyClaimed(UUID campaignId, String subject) {
        return jdbc.sql("SELECT 1 FROM mkt_push_send WHERE campaign_id = :c AND subject = :s").param("c", campaignId).param("s", subject)
                .query(Integer.class).optional().isPresent();
    }

    /** A creative field is either one string for every language or an object by locale with ru as the fallback. */
    static Optional<String> text(JsonNode creative, String field, String locale) {
        JsonNode v = creative.get(field);
        if (v == null || v.isNull()) return Optional.empty();
        String s;
        if (v.isString()) s = v.asText();
        else if (v.isObject()) s = v.hasNonNull(locale) ? v.get(locale).asText() : v.hasNonNull("ru") ? v.get("ru").asText() : null;
        else return Optional.empty();
        return s == null || s.isBlank() ? Optional.empty() : Optional.of(s.strip());
    }

    private static ApiException invalid(String message) {
        return new ApiException(HttpStatus.CONFLICT, "invalid_state", message);
    }
}
