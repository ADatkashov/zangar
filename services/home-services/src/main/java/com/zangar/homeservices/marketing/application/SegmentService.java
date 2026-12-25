package com.zangar.homeservices.marketing.application;

import com.zangar.homeservices.marketing.domain.SegmentRule;
import com.zangar.homeservices.web.ApiException;
import java.time.OffsetDateTime;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import tools.jackson.databind.JsonNode;
import tools.jackson.databind.ObjectMapper;

/**
 * Audience segments computed from real data on demand. Control sees only counts, and a count below
 * {@link #MIN_COHORT} is hidden (k-anonymity), so a narrow rule cannot be used to single out a person.
 */
@Service
public class SegmentService {
    static final int MIN_COHORT = 10;

    public record SegmentView(UUID id, String name, JsonNode rule, boolean active, String createdAt) {}

    /** size and pushReachable are null when the cohort is smaller than the minimum. */
    public record Estimate(UUID segmentId, Long size, Long pushReachable, boolean belowThreshold, int minCohort) {}

    private static final String UNIVERSE = """
            WITH u AS (
                SELECT s.subject, coalesce(o.n, 0) AS orders_completed, p.city,
                       CASE WHEN o.last_at IS NULL THEN NULL
                            ELSE floor(extract(epoch FROM (now() - o.last_at)) / 86400)::int END AS days_since_last_order
                FROM (SELECT subject FROM user_profile UNION SELECT consumer_subject FROM booking_request) s
                LEFT JOIN user_profile p ON p.subject = s.subject
                LEFT JOIN (SELECT consumer_subject, count(*) AS n, max(slot_start) AS last_at
                           FROM booking_request WHERE status = 'completed' GROUP BY consumer_subject) o ON o.consumer_subject = s.subject
            )
            """;

    private final JdbcClient jdbc;
    private final ObjectMapper mapper;

    SegmentService(JdbcClient jdbc, ObjectMapper mapper) {
        this.jdbc = jdbc;
        this.mapper = mapper;
    }

    @Transactional
    public SegmentView create(String actor, String name, JsonNode rule) {
        validate(rule);
        UUID id = UUID.randomUUID();
        jdbc.sql("INSERT INTO mkt_segment (id, name, rule, created_by) VALUES (:id, :n, CAST(:r AS jsonb), :a)")
                .param("id", id).param("n", name.strip()).param("r", rule.toString()).param("a", actor).update();
        return view(id);
    }

    public SegmentView view(UUID id) {
        return jdbc.sql("SELECT id, name, rule::text, active, created_at FROM mkt_segment WHERE id = :id").param("id", id)
                .query((rs, n) -> map(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getBoolean(4), rs.getObject(5, OffsetDateTime.class)))
                .optional().orElseThrow(() -> new ApiException(HttpStatus.NOT_FOUND, "segment_not_found", "Segment not found"));
    }

    public List<SegmentView> list() {
        return jdbc.sql("SELECT id, name, rule::text, active, created_at FROM mkt_segment ORDER BY created_at DESC LIMIT 200")
                .query((rs, n) -> map(rs.getObject(1, UUID.class), rs.getString(2), rs.getString(3), rs.getBoolean(4), rs.getObject(5, OffsetDateTime.class))).list();
    }

    @Transactional
    public SegmentView deactivate(UUID id) {
        int n = jdbc.sql("UPDATE mkt_segment SET active = false, updated_at = current_timestamp WHERE id = :id").param("id", id).update();
        if (n == 0) throw new ApiException(HttpStatus.NOT_FOUND, "segment_not_found", "Segment not found");
        return view(id);
    }

    @Transactional(readOnly = true)
    public Estimate estimate(UUID id) {
        return estimateRule(id, view(id).rule());
    }

    /** Estimate of an unsaved rule, for the editor. */
    @Transactional(readOnly = true)
    public Estimate preview(JsonNode rule) {
        return estimateRule(null, rule);
    }

    private Estimate estimateRule(UUID id, JsonNode rule) {
        SegmentRule.Compiled c = compileOrReject(rule);
        Map<String, Object> params = new HashMap<>(c.params());
        long size = jdbc.sql(UNIVERSE + "SELECT count(*) FROM u WHERE " + c.where()).params(params).query(Long.class).single();
        long reachable = jdbc.sql(UNIVERSE + "SELECT count(*) FROM u WHERE " + c.where()
                + " AND EXISTS (SELECT 1 FROM mkt_consent k WHERE k.subject = u.subject AND k.channel = 'push' AND k.granted)")
                .params(params).query(Long.class).single();
        if (size < MIN_COHORT) return new Estimate(id, null, null, true, MIN_COHORT);
        return new Estimate(id, size, reachable < MIN_COHORT ? null : reachable, false, MIN_COHORT);
    }

    /** Server-internal: subjects of a segment who consented to push. Never exposed through an endpoint. */
    List<String> pushAudience(UUID id, int limit, UUID excludeHandledInCampaign) {
        SegmentView s = view(id);
        if (!s.active()) return List.of();
        SegmentRule.Compiled c = compileOrReject(s.rule());
        return jdbc.sql(UNIVERSE + "SELECT u.subject FROM u WHERE " + c.where()
                + " AND EXISTS (SELECT 1 FROM mkt_consent k WHERE k.subject = u.subject AND k.channel = 'push' AND k.granted)"
                + " AND NOT EXISTS (SELECT 1 FROM mkt_push_send x WHERE x.campaign_id = :xcampaign AND x.subject = u.subject)"
                + " ORDER BY u.subject LIMIT " + Math.min(Math.max(limit, 0), 100_000))
                .params(withExclusion(c.params(), excludeHandledInCampaign)).query(String.class).list();
    }

    private static Map<String, Object> withExclusion(Map<String, Object> params, UUID campaign) {
        Map<String, Object> all = new HashMap<>(params);
        all.put("xcampaign", campaign);
        return all;
    }

    private void validate(JsonNode rule) {
        compileOrReject(rule);
    }

    private SegmentRule.Compiled compileOrReject(JsonNode rule) {
        try {
            return SegmentRule.compile(rule);
        } catch (IllegalArgumentException e) {
            throw new ApiException(HttpStatus.UNPROCESSABLE_ENTITY, "invalid_segment_rule", e.getMessage());
        }
    }

    private SegmentView map(UUID id, String name, String rule, boolean active, OffsetDateTime at) {
        return new SegmentView(id, name, mapper.readTree(rule), active, at.toString());
    }
}
